![Game Version](https://img.shields.io/badge/WoW-3.3.5a-blue.svg)
![Version](https://img.shields.io/badge/Version-1.2.0-green)
![Status](https://img.shields.io/badge/Status-Active-success)
![Lua](https://img.shields.io/badge/Lua-5.1-2C2D72)

![Frame Health/Porcent](images/banner.png)

# Frame Health/Porcent

## 📖 Descripción

**Frame Health/Porcent** es un addon para World of Warcraft 3.3.5a que mejora los frames de unidad de Blizzard: muestra la vida y el maná con **valor / porcentaje** en Player, Target, Focus y Target del Target, permite **mover y escalar** cada frame y cambia el marco del jugador por estilos personalizados de **Demon Hunter** y **Death Knight**.

Todo se configura desde un panel dentro del juego, sin necesidad de comandos.

> [!NOTE]
> Compatible con World of Warcraft 3.3.5a (cliente 30300).

> [!TIP]
> Abre el panel con `/fhp config` o en *Menú → Interfaz → AddOns → Frame Health/Porcent*.

---

## ✨ Características

* ✔ Vida con valor / % en Player, Target y Focus.
* ✔ Maná con valor / % (solo el maná; ira, energía y poder rúnico usan actual / máximo).
* ✔ Barra extra de maná del druida en forma de oso y felina.
* ✔ Tres formatos de texto: completo, corto o solo porcentaje.
* ✔ Estilos de marco Demon Hunter y Death Knight, o el original de Blizzard.
* ✔ Borde de combate con la forma de cada estilo y color de amenaza.
* ✔ Círculo de nivel e icono de descanso (zzz) en los estilos personalizados.
* ✔ Frames movibles y escala independiente por frame.
* ✔ Target del Target visible también cuando te targeteas a ti mismo.
* ✔ Panel de opciones integrado en la interfaz del juego.

---

## 📸 Capturas de Pantalla

### 🎨 Estilos del Player

![Estilos DH y DK](images/estilos.png)

### 🔥 Borde de combate

En combate el marco se rodea de un brillo con la forma exacta del estilo. Si tienes amenaza sobre un enemigo, toma el color de amenaza de Blizzard (amarillo, naranja o rojo).

![Borde de combate](images/borde_combate.png)

### 🔢 Formatos de texto

![Formatos de texto](images/formatos.png)

### ⚡ Recursos y descanso

![Recursos y descanso](images/recursos.png)

---

## ⚙️ Panel de Opciones

| Sección | Opciones |
| :--- | :--- |
| **Estilo del Player** | Demon Hunter, Death Knight u Original |
| **Formato** | Completo (`25300 / 85%`), Corto (`25.3k / 85%`) o `%` |
| **Posición** | Desbloquear frames para arrastrarlos |
| **Borde de combate** | Vista de prueba y posición horizontal / vertical |
| **Target del Target** | Mostrar u ocultar el texto de vida |
| **Escala** | Player, Target, Focus y Target del Target (0.3 a 3) |
| **Ajustes finos** | Altura de los textos y de las barras |

Los valores numéricos se escriben directamente en su casilla y se aplican con **Enter**.

---

## 💬 Comandos

| Comando | Descripción |
| :---: | :---: |
| `/fhp config` | Abrir el panel de opciones |
| `/fhp dh` · `/fhp dk` · `/fhp original` | Cambiar el estilo del Player |
| `/fhp move` · `/fhp lock` | Desbloquear / bloquear frames |
| `/fhp reset` | Restablecer posiciones y escalas |
| `/fhp texto completo` · `corto` · `porcentaje` | Formato del texto |
| `/fhp altura X` | Subir / bajar los textos de las barras |
| `/fhp barras X` | Subir / bajar las barras del Player (DH/DK) |
| `/fhp borde prueba` · `/fhp borde X Y` | Ver / mover el borde de combate |
| `/fhpscale player\|target\|focus\|tot X` | Escala de cada frame |
| `/fhp help` | Lista de comandos |

---

## 📦 Instalación

1. Descarga el repositorio (**Code → Download ZIP**).
2. Descomprime y renombra la carpeta a `FrameHealthPorcent` si se llama distinto (por ejemplo `FrameHealthPorcent-main`).
3. Cópiala en `World of Warcraft\Interface\AddOns\`.
4. Reinicia el juego por completo.

> [!IMPORTANT]
> Las texturas (`media/*.blp` y `media/*.tga`) solo se cargan al abrir el juego; si actualizas el addon con el juego abierto, `/reload` no basta.

---

## 🔹 Compatibilidad

| Frame | Vida | Poder | Mover | Escala |
| :---: | :---: | :---: | :---: | :---: |
| Player | ✅ | ✅ | ✅ | ✅ |
| Target | ✅ | ✅ | ✅ | ✅ |
| Focus | ✅ | ✅ | ✅ | ✅ |
| Target del Target | ✅ (opcional) | — | ✅ | ✅ |
| Target del Focus | ✅ (opcional) | — | — | — |

> [!NOTE]
> El Target del Target es un frame protegido: si te targeteas a ti mismo en combate, aparece al salir de combate.

---

## ❤️ Créditos

Addon creado por **Crok**.

Adaptado para World of Warcraft 3.3.5a.
