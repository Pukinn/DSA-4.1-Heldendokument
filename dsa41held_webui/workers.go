package main

import (
	"bytes"
	"encoding/binary"
	"fmt"
	"io"
	"io/ioutil"
	"log"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
	
	"golang.org/x/net/websocket"
)

type Worker struct {
	workdir string
}

func (w *Worker) init(workdir string) {
	w.workdir = workdir
}

func (w *Worker) run(c chan processingRequest) {
	for {
		request := <-c
		if request.c == nil {
			break
		}
		defer func() {
			if err := recover(); err != nil {
				sendWithStatus(request.c, 1, []byte(fmt.Sprint("error while building PDF:", err)))
			}
		}()
		w.buildPdf(request.c)
		request.finished <- struct{}{}
	}
}

func wsHandler(c *websocket.Conn) {
	resp := make(chan struct{})
	select {
	case rqChannel <- processingRequest{c, resp}:
		_ = <-resp
		break
	default:
		sendWithStatus(c, 3, []byte{})
	}
}

// Höchstgröße einer hochgeladenen Datei
const maxUpload = 64 << 20

// readChunk liest ein Datenpaket: 4 Byte Länge (big endian), danach so viele Bytes Inhalt.
// Der Browser teilt große Nachrichten auf mehrere Websocket-Frames auf. Message.Receive behandelt jeden Frame
// als eigene Nachricht und würde nur den ersten Teil einer Datei liefern. Conn.Read dagegen liefert die Daten
// aller Frames als fortlaufenden Strom, unabhängig davon, wie sie aufgeteilt wurden.
func readChunk(c *websocket.Conn) ([]byte, error) {
	var header [4]byte
	if _, err := io.ReadFull(c, header[:]); err != nil {
		return nil, err
	}
	size := binary.BigEndian.Uint32(header[:])
	if size > maxUpload {
		return nil, fmt.Errorf("Datei zu groß (%d Bytes)", size)
	}
	data := make([]byte, size)
	if _, err := io.ReadFull(c, data); err != nil {
		return nil, err
	}
	return data, nil
}

func sendWithStatus(c *websocket.Conn, status byte, content []byte) {
	content = append(content, status)
	if err := websocket.Message.Send(c, content); err != nil {
		os.Stderr.WriteString("While sending to websocket: " + err.Error() + "\n")
		c.Close()
		return
	}
	// Die Verbindung darf nicht sofort geschlossen werden: Schließt der Server den Socket, bevor der Browser die
	// (große) Nachricht gelesen und sein Close-Frame beantwortet hat, antwortet das Betriebssystem mit einem Reset
	// und der Browser verwirft die noch ungelesenen Daten. Das fertige PDF kommt dann nie an. Daher warten wir,
	// bis der Browser die Verbindung von sich aus schließt (das Skript tut das nach der letzten Nachricht),
	// höchstens aber eine Weile.
	c.SetReadDeadline(time.Now().Add(30 * time.Second))
	var ignored []byte
	for websocket.Message.Receive(c, &ignored) == nil {
	}
	c.Close()
}

func (w *Worker) buildPdf(c *websocket.Conn) {
	query := c.Config().Location.Query()
	_, white := query["white"]

	// Optionales Bild für das Deckblatt: Der Parameter image nennt das Format (jpg oder png) und kündigt eine
	// zweite Nachricht mit den Bilddaten an. Es sind nur diese beiden Endungen erlaubt, da daraus der Dateiname wird.
	imageExt := ""
	if values, ok := query["image"]; ok {
		if len(values) != 1 || (values[0] != "jpg" && values[0] != "png") {
			sendWithStatus(c, 1, []byte("Unbekanntes Bildformat (erlaubt sind JPG und PNG)."))
			return
		}
		imageExt = values[0]
	}

	input, err := readChunk(c)
	if err != nil {
		os.Stderr.WriteString("websocket error: " + err.Error() + "\n")
		c.Close()
		return
	}
	var image []byte
	if imageExt != "" {
		if image, err = readChunk(c); err != nil {
			os.Stderr.WriteString("websocket error while receiving image: " + err.Error() + "\n")
			c.Close()
			return
		}
	}
	
	var baseDir string
	if w.workdir == "" {
		baseDir = os.TempDir()
	} else {
		baseDir = w.workdir
	}
	dir, err := ioutil.TempDir(baseDir, "heldendokument-")
	if err != nil {
		panic(err)
	}
	defer os.RemoveAll(dir)
	
	{
		f, err := os.Create(filepath.Join(dir, "held.lua"))
		if err != nil {
			os.Stderr.WriteString("error while writing held.lua: " + err.Error() + "\n")
			c.Close()
			return
		}
		if _, err := f.Write(input); err != nil {
			os.Stderr.WriteString("error while writing held.lua: " + err.Error() + "\n")
			c.Close()
			f.Close()
			return
		}
		f.Close()
	}
	
	imageName := ""
	if imageExt != "" && len(image) > 0 {
		imageName = "bild." + imageExt
		if err := ioutil.WriteFile(filepath.Join(dir, imageName), image, 0600); err != nil {
			os.Stderr.WriteString("error while writing " + imageName + ": " + err.Error() + "\n")
			c.Close()
			return
		}
	}

	validate := exec.Command("dsa41held", "validate", "held.lua")
	checker := ProgressChecker{InitialState, c, 0, nil, strings.Builder{}, 0, "", bytes.Buffer{}}
	validate.Stdout = &checker
	validate.Stderr = &checker
	validate.Dir = dir
	if err := validate.Start(); err != nil {
		panic(err)
	}
	if err := validate.Wait(); err != nil {
		log.Printf("error while validating input: %s\n", err.Error())
		sendWithStatus(c, 1, checker.fullOutput.Bytes())
		return
	}
	
	args := []string{"pdf"}
	if white {
		args = append(args, "-w")
	}
	if imageName != "" {
		args = append(args, "-i", imageName)
	}
	args = append(args, "held.lua")
	held := exec.Command("dsa41held", args...)
	held.Stdout = &checker
	held.Stderr = &checker
	held.Dir = dir
	if err := held.Start(); err != nil {
		panic(err)
	}
	if err := held.Wait(); err != nil {
		log.Printf("error while processing: %s\n", err.Error())
		sendWithStatus(c, 1, checker.fullOutput.Bytes())
	} else {
		pdf, _ := ioutil.ReadFile(filepath.Join(dir, "held.pdf"))
		sendWithStatus(c, 2, pdf)
	}
}