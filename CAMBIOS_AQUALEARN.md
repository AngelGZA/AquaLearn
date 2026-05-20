# Cambios realizados

## Carga de preguntas

- Se reforzó el botón **Cargar preguntas** del menú principal.
- El juego ahora normaliza y valida el JSON antes de guardarlo en `user://questions.json`.
- Se aceptan tres formatos:
  - Formato completo con `subjects` y `questions`.
  - Formato simple `{ "questions": [...] }`.
  - Lista directa de preguntas `[...]`.
- Las preguntas pueden usar nombres de campos en español o inglés:
  - `prompt`, `question`, `pregunta` o `text`.
  - `choices`, `options` u `opciones`.
  - `answer_index`, `correct_index`, `respuesta_index`, `answer`, `correct` o `respuesta`.
- Si el banco cargado falla, el juego vuelve al banco incluido en `res://data/questions.json`.

## Banco de preguntas

- El archivo `data/questions.json` ahora incluye 96 preguntas.
- Cada materia tiene 24 preguntas:
  - Inglés
  - Matemáticas
  - Ciencias
  - Historia
- Las preguntas están distribuidas en dificultades 1 a 4 para reducir repeticiones.
- Se agregó `data/questions_template.json` como ejemplo para cargar nuevas preguntas.

## Mini-juego Salva al pez

- Se agregaron nuevas secuencias para que el minijuego sea más variado:
  - Peces por dirección.
  - Peces por color/tipo.
  - Peces combinando dirección y tipo.
  - Secuencias numéricas de suma.
  - Secuencias numéricas alternadas.
  - Secuencias numéricas multiplicativas.
  - Secuencias de figuras.
  - Secuencias de basura/objetos del océano.
- Se añadieron opciones con números y símbolos usando etiquetas generadas por código, sin depender de nuevas escenas.
- Se mantiene el sistema de puntaje, vidas, pez dorado y tiburón.
