![Game Version](https://img.shields.io/badge/WoW-3.3.5a-blue.svg)
![Version](https://img.shields.io/badge/Version-1.9.4-green)
![Status](https://img.shields.io/badge/Status-Active-success)
![Lua](https://img.shields.io/badge/Lua-5.1-2C2D72)

# Frame Health/Porcent
<img width="1000" height="300" alt="banner" src="https://github.com/user-attachments/assets/3e69ee98-9e1a-40cf-8d46-e01361f46520" />


## 📖 Descripción

**Frame Health/Porcent** es un addon para World of Warcraft 3.3.5a que mejora los frames de unidad de Blizzard. Muestra la vida y el maná con **valor / porcentaje** en Player, Target, Focus y Target del Target, y permite **mover y escalar** cada frame con una **cuadrícula de alineación**. También puedes cambiar el marco del jugador por **marcos de clase** o por los estilos **Demon Hunter** y **Death Knight**, activar **retratos 3D** y guardar tu configuración en **perfiles** que puedes compartir con otros jugadores.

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
* ✔ **10 marcos de clase** para el Player, con opción de usar automáticamente el de tu clase.
* ✔ Estilos de marco Demon Hunter y Death Knight, o el original de Blizzard.
* ✔ **Retratos 3D** animados en Player, Target y Focus, o retratos 2D clásicos.
* ✔ Borde de combate con la forma de cada marco y color de amenaza.
* ✔ Círculo de nivel e icono de descanso (zzz) en los marcos personalizados.
* ✔ Frames movibles con **cuadrícula de alineación** (estilo Align) y escala independiente por frame.
* ✔ Barra de lanzamiento del Player movible, escalable u oculta.
* ✔ Barra de lanzamiento del Focus unida al tamaño de su frame.
* ✔ **Perfiles**: guardar, cargar, exportar e importar como texto (estilo WeakAuras / ElvUI) o enviar a otro jugador.
* ✔ Tres perfiles incluidos: **Por defecto**, **Heal** y **DPS/Tank**.
* ✔ Target del Target visible también cuando te targeteas a ti mismo.
* ✔ Panel de opciones integrado en la interfaz del juego.

---

## 📸 Capturas de Pantalla

### 🛡️ Marcos de clase

Cada clase tiene su propio marco. Las barras se ven a través de las ranuras del marco, igual que en el de Blizzard. Con **Mi clase** (`/fhp auto`) el addon usa automáticamente el marco de la clase del personaje con el que entras.

<!-- Arrastra aquí marcos_clase.png -->

### 🎨 Estilos DH y DK

<img width="1372" height="346" alt="estilos" src="https://github.com/user-attachments/assets/dad14a16-b1a6-492b-a407-26c355693d01" />

### 🔥 Borde de combate

En combate el marco se rodea de un brillo con su forma exacta. Si tienes amenaza sobre un enemigo, el brillo toma el color de amenaza de Blizzard (amarillo, naranja o rojo).

<img width="1372" height="346" alt="borde_combate" src="https://github.com/user-attachments/assets/67acf2db-5b81-4e99-b3e4-42e90d91b608" />

### 🔢 Formatos de texto

<img width="2068" height="346" alt="formatos" src="https://github.com/user-attachments/assets/ce8fff6a-156d-4390-a30a-0fa5fa455d0a" />

### ⚡ Recursos y descanso

<img width="2068" height="346" alt="recursos" src="https://github.com/user-attachments/assets/61ddbc20-915d-4839-a72b-de7ef5734171" />

---

## 🎭 Retratos 3D

Player, Target y Focus pueden mostrar el **modelo 3D animado** de la unidad en lugar del retrato plano.

* Se activa o desactiva en el panel (sección **Retratos**) o con `/fhp 3d` y `/fhp 2d`.
* El tamaño del modelo se ajusta con **Tamaño del retrato 3D** (0.87 por defecto).
* Si la unidad está demasiado lejos para cargar su modelo, se muestra el retrato 2D hasta que se acerque.

> [!NOTE]
> El cliente 3.3.5a no permite recortar un modelo 3D en círculo. El modelo va por debajo del arte del marco, de modo que el aro tapa sus orillas, y tiene un fondo negro redondo detrás.

---

## 📐 Mover frames y cuadrícula

Con **Desbloquear frames** aparece un recuadro sobre cada frame para arrastrarlo: azul para Player, Target y Focus, y naranja para Target del Target y la barra de lanzamiento.

* La **cuadrícula** se dibuja en píxeles reales de tu pantalla, así que queda exacta con cualquier resolución, en ventana o a pantalla completa.
* El tamaño de la cuadrícula se elige entre 8 y 256 píxeles.
* Puede mostrarse sola al desbloquear los frames.

---

## 💾 Perfiles

Desde **Perfiles: guardar, cargar y compartir...** (o `/fhp perfiles`) puedes:

* **Guardar** tu configuración actual con un nombre y **cargarla** o **borrarla** después.
* **Exportar** un perfil como texto (`!FHP:1!...`) para pegarlo en Discord o donde quieras, e **importar** el texto que te pase otro jugador.
* **Enviar** un perfil directamente a otro jugador que tenga el addon. Le aparecerá una ventana para aceptarlo.

Se incluyen tres perfiles listos para usar: **Por defecto**, **Heal** y **DPS/Tank**.

> [!WARNING]
> Si usas ElvUI con sus unit frames activos, ElvUI oculta los frames de Blizzard y este addon no se verá. Desactiva los unit frames de ElvUI para usarlo.

---

## ⚙️ Panel de Opciones

| Sección | Opciones |
| :--- | :--- |
| **Estilo del Player** | Mi clase, los 10 marcos de clase, Demon Hunter, Death Knight u Original |
| **Formato** | Completo (`25300 / 85%`), Corto (`25.3k / 85%`) o `%` |
| **Posición** | Desbloquear frames, cuadrícula y tamaño de la cuadrícula |
| **Escala** | Player, Target, Focus y Target del Target (0.3 a 3), Focus con su barra de lanzamiento unida |
| **Ajustes finos** | Altura de los textos y de las barras |
| **Borde de combate** | Vista de prueba y posición horizontal / vertical |
| **Target del Target** | Mostrar u ocultar el texto de vida |
| **Barra de lanzamiento** | Mostrar, mover y escalar la barra del Player |
| **Retratos** | Retratos 3D o 2D y tamaño del modelo 3D |
| **Perfiles** | Guardar, cargar, exportar, importar y enviar |

Los valores numéricos se escriben directamente en su casilla y se aplican con **Enter**.

---

## 💬 Comandos

| Comando | Descripción |
| :---: | :---: |
| `/fhp config` | Abrir el panel de opciones |
| `/fhp perfiles` | Abrir la ventana de perfiles |
| `/fhp perfil defecto` · `heal` · `dps` | Cargar un perfil incluido |
| `/fhp auto` | Usar el marco de tu clase |
| `/fhp guerrero` · `paladin` · `cazador` · `picaro` · `sacerdote` | Marco de esa clase |
| `/fhp caballero` · `chaman` · `mago` · `brujo` · `druida` | Marco de esa clase |
| `/fhp dh` · `/fhp dk` · `/fhp original` | Estilo DH, DK u Original |
| `/fhp 3d` · `/fhp 2d` | Retratos 3D o 2D |
| `/fhp move` · `/fhp lock` | Desbloquear / bloquear frames |
| `/fhp grid` · `/fhp grid 32` | Mostrar / ocultar la cuadrícula o cambiar su tamaño |
| `/fhp barra` | Mostrar / ocultar la barra de lanzamiento |
| `/fhp cast` | Activar / desactivar mover la barra de lanzamiento |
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
> Las texturas (`media/*.blp` y `media/*.tga`) solo se cargan al abrir el juego. Si actualizas el addon con el juego abierto, `/reload` no basta: cierra el juego y vuelve a abrirlo.

> [!TIP]
> Al actualizar, borra antes la carpeta vieja del addon para no dejar texturas de versiones anteriores.

---

## 🔹 Compatibilidad

| Frame | Vida | Poder | Mover | Escala | Retrato 3D |
| :---: | :---: | :---: | :---: | :---: | :---: |
| Player | ✅ | ✅ | ✅ | ✅ | ✅ |
| Target | ✅ | ✅ | ✅ | ✅ | ✅ |
| Focus | ✅ | ✅ | ✅ | ✅ | ✅ |
| Target del Target | ✅ (opcional) | — | ✅ | ✅ | — |
| Target del Focus | ✅ (opcional) | — | — | — | — |
| Barra de lanzamiento | — | — | ✅ | ✅ | — |

> [!NOTE]
> El Target del Target es un frame protegido: si te targeteas a ti mismo en combate, aparece al salir de combate.

---

## ❤️ Créditos

Addon creado por **Crok**.

Adaptado para World of Warcraft 3.3.5a.
