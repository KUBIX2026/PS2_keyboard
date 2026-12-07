# PS/2 Keyboard

---

## Protocolo

PS/2 es una interfaz serial **síncrona, bidireccional y half-duplex** entre un **dispositivo** y un **host**.

- *Host*: quien recibe las teclas y puede enviar comandos.
- *Dispositivo*: el teclado. El dispositivo **siempre** genera el reloj; el host tiene el control final del bus.
- *Síncrona*: cada bit viaja acompañado de un pulso de reloj, que indica cuándo leerlo.
- *Bidireccional*: La comunicación se lleva a cabo del teclado al host y viceversa.
- *Half-duplex*: La información viaja en ambos sentidos, pero únicamente envía o recibe en el momento, nunca hace ambas cosas a la vez.

Para una mayor comprensión en cuanto al concepto de half-duplex o semidúplex, se puede tomar en cuenta la siguiente gráfica:

<p align="center">
  <img src="Imagenes/semiduplexhighway.jfif" alt="PS/2" width="700">
</p>

### Interfaz física

El puerto PS/2 usa dos líneas de señal: **DATA** y **CLK**, más alimentación y tierra.

<table align="center">
  <tr>
    <td align="center">
      <img src="Imagenes/Pines_PS2_female.png" alt="Conector PS/2 hembra" width="220">
    </td>
    <td align="center">
      <img src="Imagenes/Pines_PS2_male.png" alt="Conector PS/2 macho" width="220">
    </td>
    <td>
      <table>
        <tr><th>Pin</th><th>Función</th></tr>
        <tr><td>1</td><td>Data</td></tr>
        <tr><td>2</td><td>Reservado</td></tr>
        <tr><td>3</td><td>GND</td></tr>
        <tr><td>4</td><td>+5 V</td></tr>
        <tr><td>5</td><td>Clock</td></tr>
        <tr><td>6</td><td>Reservado</td></tr>
      </table>
    </td>

  </tr>
</table>

Las líneas DATA y CLK son de **colector abierto** (*open-collector*): ni el host ni el dispositivo ponen un `1` de forma activa, solo bajan la línea a `0` o la sueltan, y una resistencia de *pull-up* la lleva a `1`. Por eso, en reposo ambas líneas están en alto, y cualquiera de los dos puede bajar una línea sin riesgo de cortocircuito (la línea se comporta como un AND cableado de lo que ponen ambos). En la FPGA esto se modela con una salida que vale `0` o alta impedancia (`Z`), y siempre se lee el valor real de la línea.

> **Niveles de tensión.** Los teclados PS/2 se alimentan a +5 V, mientras que los pines de la FPGA trabajan a 3,3 V. Hay que verificar que las líneas no lleven 5 V directamente a la FPGA (pull-ups a 3,3 V o adaptación de niveles).

**Estados del bus**

| CLK | DATA | Estado |
| :---: | :---: | :--- |
| 1 | 1 | Reposo (*idle*): el teclado puede transmitir y el host puede iniciar un envío |
| 0 | x | Comunicación inhibida por el host |
| 1 | 0 | El host solicita enviar (*request-to-send*) |

<details>
<summary><strong>Reglas generales del protocolo</strong></summary>
<ul>
  <li>Al presionarse una tecla, el microcontrolador del propio teclado envía el paquete de bits que la representa por la línea DATA.</li>
  <li>El teclado siempre genera el reloj, incluso cuando el host es quien envía los datos.</li>
  <li>El host puede bloquear (inhibir) la comunicación en cualquier momento, bajando CLK al menos <strong>100 µs</strong>.</li>
  <li>Si el host bloquea antes del 11.º pulso de reloj durante una transmisión teclado → host, el teclado aborta y <strong>retransmite el bloque completo</strong> cuando el host libere CLK.</li>
  <li>Cada byte viaja en una trama de 11 bits (si va del host al teclado, son 12 bits, contando el ACK).</li>
  <li>Si ambos quieren hablar a la vez, <strong>gana el host</strong>: el teclado, al ver CLK o DATA en bajo antes de transmitir, no envía y atiende al host.</li>
</ul>
</details>

## La trama

### Formato

Cada byte se envía en una trama serial con 1 bit de inicio, 8 bits de datos (del bit menos significativo, D0, al más significativo, D7), 1 bit de paridad impar y 1 bit de parada.

| Bit | Función | Valor |
| :---: | :--- | :--- |
| 1 | Start | Siempre `0` |
| 2 | D0 (LSB) | Dato |
| 3 | D1 | Dato |
| 4 | D2 | Dato |
| 5 | D3 | Dato |
| 6 | D4 | Dato |
| 7 | D5 | Dato |
| 8 | D6 | Dato |
| 9 | D7 (MSB) | Dato |
| 10 | Paridad | Paridad impar |
| 11 | Stop | Siempre `1` |
| 12 | ACK | Sólo en host → teclado: el teclado baja DATA para confirmar |

> **No confundir dos "ACK".** El *bit* ACK (bit 12) es parte de la trama, existe solo cuando el host envía y lo genera el teclado a nivel físico. El *byte* `FA` (también llamado ACK) es la respuesta del teclado a nivel de comando, y se recibe como cualquier otro byte.

**Ejemplo.** El byte `1C` (tecla A) se ve en DATA, en orden de envío, como:

`0` · `0 0 1 1 1 0 0 0` · `0` · `1`  →  start · D0…D7 · paridad · stop

### Paridad impar

La paridad del protocolo PS/2 es **impar**, y es la que fija el estándar: el número total de unos entre los 8 bits de datos y el bit de paridad debe ser impar. Por tanto, el bit de paridad vale `1` cuando los datos tienen una cantidad **par** de unos, y `0` cuando tienen una cantidad impar:

`paridad = ~(D0 ^ D1 ^ D2 ^ D3 ^ D4 ^ D5 ^ D6 ^ D7)`

| Byte | Unos en D0–D7 | Bit de paridad |
| :---: | :---: | :---: |
| `1C` | 3 | 0 |
| `5A` | 4 | 1 |
| `F0` | 4 | 1 |
| `00` | 0 | 1 |
| `FF` | 8 | 1 |

Quien recibe debe verificar la paridad. Si el **teclado** detecta paridad incorrecta en un comando del host, responde `FE` (*Resend*), pidiendo que se repita. Si es el **host** quien detecta paridad incorrecta en un byte del teclado, debe descartar ese byte y puede pedir su retransmisión con el comando `FE`.

### Manejo de bloqueos
En caso de que el host bloquee el reloj (CLK en bajo ≥ 100 µs), el teclado guardará las teclas en un buffer de <strong>16 bytes</strong> y las enviará cuando el host libere CLK. Si el buffer se llena, las teclas nuevas se ignoran y el teclado lo avisa con un código de desbordamiento (`00` o `FF`, ver tabla de códigos de control).
<details>
<summary>Temporización</summary>

| Parámetro | Valor |
| :--- | :--- |
| Frecuencia de reloj | 10 – 16.7 kHz |
| CLK en alto | 30 – 50 µs |
| CLK en bajo | 30 – 50 µs |
| Cambio de DATA respecto al flanco de subida de CLK | entre 5 y 25 µs después |
| Cambio de DATA respecto al flanco de bajada de CLK | entre 5 y 25 µs antes |
| CLK alto continuo antes de que el teclado transmita | ≥ 50 µs |

Para diseñar o emular un dispositivo/host, el dato se modifica o muestrea hacia la mitad de cada celda, unos 15–25 µs después de la transición de reloj correspondiente.

**Relación con el reloj de la FPGA.** Con un reloj de sistema de 27 MHz (Tang Nano 9K), un periodo de CLK PS/2 de 60 a 100 µs equivale a unos 1 600 – 2 700 ciclos de FPGA. El reloj PS/2 es mucho más lento que el del sistema y **asíncrono** respecto a él, por lo que las señales deben sincronizarse antes de usarse.

</details>

### Teclado → Host

<p align="center">
  <img src="Imagenes/DTPS2_device_host.png" alt="PS/2" width="700">
</p>

El teclado genera los pulsos de reloj durante la transmisión:

1. Verifica que CLK y DATA estén en alto (si CLK está en bajo, el host está bloqueando y el teclado guarda el dato; si DATA está en bajo, el host quiere enviar y tiene prioridad).
2. Espera que CLK lleve al menos 50 µs en alto.
3. Pone el bit de inicio (`0`) en DATA y genera los pulsos de reloj.
4. Cada bit se coloca en DATA con CLK en alto y el host lo lee en el **flanco de bajada** de CLK.
5. Tras 11 pulsos (start, 8 datos, paridad, stop) el bus vuelve a idle.

| Ciclo de reloj | 1 | 2 – 9 | 10 | 11 |
| :--- | :---: | :---: | :---: | :---: |
| Bit en DATA | Start (0) | D0 … D7 | Paridad | Stop (1) |

### Host → Teclado

<p align="center">
  <img src="Imagenes/DTPS2_host_device.png" alt="PS/2" width="700">
</p>

El teclado sigue generando el reloj, pero el host es quien pone los datos:

1. El host baja **CLK** al menos 100 µs (inhibe).
2. El host baja **DATA** (start bit / request-to-send).
3. El host **suelta CLK**.
4. El teclado detecta la solicitud (la revisa en intervalos no mayores a 10 ms) y empieza a generar reloj.
5. Con cada pulso, el host espera el **flanco de bajada** de CLK y coloca el siguiente bit en DATA **mientras CLK está en bajo**; el teclado lo lee **en el flanco de subida** (al revés que en teclado → host). El bit de start ya lo puso la solicitud del paso 2, por lo que el primer pulso de reloj corresponde a D0.
6. Se envían los 8 bits de datos (LSB primero) y el bit de paridad.
7. El host **suelta DATA** (stop bit = `1`).
8. El teclado confirma con el **bit ACK**: baja DATA y genera un último pulso de reloj.
9. El teclado suelta DATA y CLK; el bus vuelve a idle.

Contando los pulsos de reloj generados por el teclado, son 11: 8 de datos, 1 de paridad, 1 de stop y 1 de ACK. Antes de iniciar un nuevo envío, el host debe esperar a que el bus esté libre (CLK y DATA en alto).

Si el host no suelta DATA tras el 11.º pulso, el teclado sigue generando pulsos hasta que lo haga y luego reporta un error. El host puede abortar antes del 11.º pulso bajando CLK ≥ 100 µs.

**Límites de tiempo que el host debe vigilar:**

| Evento | Tiempo máximo |
| :--- | :---: |
| Que el teclado empiece a generar reloj tras la solicitud | 15 ms |
| Duración de todo el paquete (desde que el teclado empieza a generar reloj) | 2 ms |
| Respuesta del teclado tras soltar CLK (si el comando la requiere) | 20 ms |

Si no se cumple alguno, el host debe generar un error.

---

## ¿Qué envía el teclado al host?

### Códigos de tecla (scan codes, set 2)

El set 2 es el conjunto por defecto. El teclado envía uno o más bytes cada vez que una tecla se **presiona**, se **mantiene** o se **suelta**.

| Evento | Qué envía | Ejemplo con la tecla A (`1C`) |
| :--- | :--- | :--- |
| Presionar (*make*) | Código de la tecla | `1C` |
| Mantener presionada | El código *make* se repite periódicamente (tras un retardo inicial; por defecto ≈ 500 ms de retardo y ≈ 10,9 repeticiones por segundo, configurable con `F3`) | `1C 1C 1C …` |
| Soltar (*break*) | `F0` seguido del código de la tecla | `F0 1C` |
| Tecla extendida, presionar | `E0` seguido del código | flecha ↑: `E0 75` |
| Tecla extendida, soltar | `E0 F0` seguido del código | flecha ↑: `E0 F0 75` |

**Combinaciones.** Cada tecla genera su propia secuencia. Por ejemplo, Shift izquierdo + A presionadas y soltadas en orden inverso:

`12` (Shift ↓) · `1C` (A ↓) · `F0 1C` (A ↑) · `F0 12` (Shift ↑)

El driver debe recibir byte por byte y decidir, según el prefijo (`E0`, `F0`), si el siguiente código es make, break o extendido. Reglas prácticas para el driver:

- `F0` y `E0` no son teclas: son **prefijos** que modifican el byte siguiente, así que hay que recordarlos entre bytes (con banderas) y borrarlos una vez consumido el código.
- En una tecla extendida soltada, el orden es `E0`, luego `F0`, luego el código.
- Varias teclas extendidas comparten el segundo byte con teclas del teclado numérico (por ejemplo, `75` es el `8` del teclado numérico y también la flecha ↑ con prefijo `E0`). Para distinguirlas hay que conocer si se recibió `E0` antes.
- Las repeticiones de una tecla mantenida llegan como el mismo código *make*. No deben interpretarse como nuevas pulsaciones: el estado del botón ya es "presionado".

### Tabla de códigos (set 2)

<p align="center">
  <img src="Imagenes/Scan_codes.png" alt="PS/2" width="700">
</p>

**Teclas extendidas (prefijo `E0`)**

| Tecla | Make | Break |
| :--- | :---: | :---: |
| ↑ | `E0 75` | `E0 F0 75` |
| ↓ | `E0 72` | `E0 F0 72` |
| ← | `E0 6B` | `E0 F0 6B` |
| → | `E0 74` | `E0 F0 74` |
| Insert | `E0 70` | `E0 F0 70` |
| Delete | `E0 71` | `E0 F0 71` |
| Home | `E0 6C` | `E0 F0 6C` |
| End | `E0 69` | `E0 F0 69` |
| Re Pág | `E0 7D` | `E0 F0 7D` |
| Av Pág | `E0 7A` | `E0 F0 7A` |
| Ctrl der. | `E0 14` | `E0 F0 14` |
| Alt der. | `E0 11` | `E0 F0 11` |
| Enter (teclado numérico) | `E0 5A` | `E0 F0 5A` |
| `/` (teclado numérico) | `E0 4A` | `E0 F0 4A` |

### Códigos de control (respuestas del teclado)

Además de las teclas, el teclado envía estos bytes al host:

| Código | Significado | Cuándo se envía |
| :---: | :--- | :--- |
| `FA` | **ACK** (acknowledge) | Confirma cada comando (y cada argumento) recibido. |
| `AA` | **Self-test passed** (BAT correcto) | Al encender o tras un reset (`FF`). |
| `FC` / `FD` | **Self-test failed** | Al encender o tras un reset (`FF`), si el autotest falla. |
| `EE` | **Echo** | Respuesta al comando `EE`. |
| `FE` | **Resend** | Pide que el host repita el último byte (por ejemplo, error de paridad). |
| `00` / `FF` | **Error** o desbordamiento del buffer | Fallo interno o buffer de teclas lleno. |
| `F0` | Prefijo **break** | Antes del código de una tecla que se suelta. |
| `E0` | Prefijo **extendido** | Antes del código de una tecla extendida. |

---

## Qué envía el host al teclado (comandos)

El host puede enviar comandos en cualquier momento. **El envío de un comando tiene prioridad** sobre la transmisión de teclas: mientras dura, el teclado no envía códigos. El teclado responde cada comando con `FA`.

### Tabla de comandos

| Comando | Nombre | Argumento | Respuesta del teclado |
| :---: | :--- | :--- | :--- |
| `ED` | **Set LEDs** | Segundo byte con el estado de los LEDs (ver tabla más abajo) | `FA` tras el comando y `FA` tras el argumento |
| `EE` | **Echo** | No requiere argumento | `EE` |
| `F0` | **Set scan code set** | Segundo byte: `01`, `02` o `03`. Con `00` se consulta el set en uso | `FA` y espera el argumento (con `00`, devuelve el set actual) |
| `F2` | **Read ID** | No requiere argumento adicional | `FA` y luego `AB 83` (ID habitual de un teclado PS/2; algunos teclados responden otro ID) |
| `F3` | **Set typematic rate/delay** | Segundo byte: bits 4:0 tasa de repetición, bits 6:5 retardo inicial | `FA` y espera el argumento |
| `F4` | **Enable** | No requiere argumento (activa el escaneo) | `FA` (limpia el buffer y habilita el envío de teclas) |
| `F5` | **Disable** | No requiere argumento (desactiva el escaneo) | `FA` (deshabilita el envío de teclas y restablece los parámetros por defecto) |
| `F6` | **Set default** | No requiere argumento | `FA` (restablece los parámetros por defecto) |
| `FE` | **Resend** | No requiere argumento (pide reenviar el último byte) | Retransmite el último byte enviado |
| `FF` | **Reset** | No requiere argumento (reinicia) | `FA` y luego `AA` (self-test) |

**Argumento del comando `ED` (LEDs)**

| Bit | 7 – 3 | 2 | 1 | 0 |
| :---: | :---: | :---: | :---: | :---: |
| LED | `0` | Caps Lock | Num Lock | Scroll Lock |

Un `1` enciende el LED correspondiente.

---

## Diagramas de flujo de alto nivel


<details>
<summary>Ver diagrama elaborado en draw.io</summary>

<p align="center">
  <img src="Imagenes/Diagrama_Funcionalidad_v2.svg" alt="Diagrama de flujo del teclado PS/2" />
</p>

</details>

<details>
<summary>Ver diagrama en mermaid</summary>

```mermaid
---
config:
  flowchart:
    curve: basis
---
graph TD
  A([Conexión]) --> B(Espera de un cambio de estado)

  B --> C{Data diferente<br/>de cero}
  C -- No --> B
  C -- Sí --> D(Recibimiento de datos)

  D -- entrar en ciclo --> E(Transporte de la señal y<br/>traducción por medio del driver)

  E -- Registro 8 bits --> F{¿El valor pertenece a la<br/>lista relevante?}

  F -- no --> G(Paso al siguiente loop<br/>de lectura de señales)
  F -- Sí --> H(Conversión de datos al formato<br/>legible por la lógica del sistema)

  H --> I(Dato retenido, disponible)
  I --> G

  G --> B
```

</details>

---

## Responsables

| Integrante |
| :--- |
| Iván Felipe Maluche Suárez |
| Kevin Javier González Luna |
| Santiago Guillén |

## Créditos y referencias

La documentación y el diseño base de esta plantilla se encuentran en el
repositorio [digital_UN](https://github.com/cicamargoba/digital_UN/tree/main/2026_1),
propiedad de [@cicamargo](https://github.com/cicamargoba).

Referencias técnicas:

- Infineon, *PS2D Software Module Datasheet (PS2D-001-13681)*: <https://www.infineon.com/assets/row/public/documents/30/396/infineon-ps2d-001-13681-software-module-datasheets-en.pdf>
- A. Chapweske, *The PS/2 Mouse/Keyboard Protocol*: <https://www.burtonsys.com/ps2_chapweske.htm>
- Network Technologies Inc., *PS/2 Keyboard & Mouse Protocols*: <https://www.networktechinc.com/ps2-prots.html>
- S. A. Edwards, *The PS/2 Keyboard and Mouse Interface* (Columbia University): <https://www.cs.columbia.edu/~sedwards/classes/2005/emsys-summer/ps2-keyboard.pdf>
- University of Toronto, *PS/2 Controller* (ECE241): <https://www.eecg.utoronto.ca/~jayar/ece241_08F/AudioVideoCores/ps2/ps2.html>
- A. Brouwer, Keyboard-internal scancodes (Stanford University, CS140): <https://www.scs.stanford.edu/10wi-cs140/pintos/specs/kbd/scancodes-9.html>
