# Proyecto final: Juego de la Vida en FPGA (ALINX AX7Z020B)

**Integrantes:**
- Justin Eliot Joao Flores Espinoza
- Osvaldo Hernandez Mendez
- Samuel Dominguez Perales

**Video (≤ 1 min):** https://youtu.be/lshMmMQnEzA

El proyecto base muestra el Juego de la Vida por HDMI a 640×480 y 60 Hz. Le hicimos cuatro cambios, cada uno con su propio commit:

| # | Cambio | Archivo | Commit |
|---|--------|---------|--------|
| 1 | Glider nuevo en el patrón inicial | `life_core.vhd` | `Cambio 1: agregar constante GLIDER…` |
| 2 | Tablero de 160×120 celdas de 4×4 px | `game_of_life_top.vhd` | `Cambio 2: tablero de 160x120…` |
| 3 | Paleta de colores propia | `game_of_life_top.vhd` | `Cambio 3: nueva paleta…` |
| 4 | Regla HighLife B36/S23 | `life_core.vhd` (y el modelo `scripts/check_life.py`) | `Cambio 4: regla HighLife…` |

---

## Cambio 1: glider nuevo

**Qué se pidió:** agregar un glider al patrón inicial que aparece al presionar KEY1.

**Dónde:** `game_of_life.srcs/sources_1/new/life_core.vhd`, constante `GLIDER` y función `init_grid`.

**Antes y después:**

```vhdl
-- Nuevo, después de ACORN
constant GLIDER : points_t := (
    (1,0),(2,1),(0,2),(1,2),(2,2));

-- En init_grid
g := place(g, GOSPER_GUN, 2, 2);
g := place(g, ACORN, COLS*2/3, ROWS*2/3);
g := place(g, GLIDER, COLS-20, 4);      -- línea agregada
```

**Por qué funciona:** `init_grid` se evalúa durante la síntesis y produce la constante `INIT_PATTERN`. Esa constante es el valor inicial de los registros del tablero y también lo que se copia a `grid` con `cmd_load` (KEY1). Al agregar `place(g, GLIDER, …)`, las cinco celdas del glider quedan "cableadas" en ese patrón y no se gasta lógica extra al ejecutar.

**Preguntas:**
- **Coordenadas:** las celdas relativas son (1,0), (2,1), (0,2), (1,2) y (2,2). La esquina va en (x0, y0) = (COLS−20, 4). Con el tablero final de 160×120 eso es **(140, 4)**: las celdas absolutas son (141,4), (142,5), (140,6), (141,6) y (142,6). Es la esquina superior derecha, lejos del glider gun (x 2–37, y 2–10) y del acorn (106, 80).
- **Dirección y bordes:** avanza en diagonal hacia **abajo a la derecha** (+x, +y), una celda cada 4 generaciones. Como el tablero es toroidal, al cruzar el borde derecho reaparece por la columna 0. En la simulación pasa cerca de la generación 76–80, a la altura de la fila 24. Al llegar abajo reaparece por arriba.

**Cómo se comprobó:** en la simulación (`tb_life_core`) el glider aparece en (140..142, 4..6) y se desplaza (+1, +1) cada 4 generaciones. En el monitor, al presionar KEY1 aparece arriba a la derecha y baja en diagonal (_segundo X del video_).

---

## Cambio 2: tablero de 160×120

**Qué se pidió:** duplicar las columnas y las filas del tablero, con celdas de 4×4 píxeles en la misma pantalla de 640×480.

**Dónde:** `game_of_life.srcs/sources_1/new/game_of_life_top.vhd`, constantes `COLS` y `ROWS`, la asignación de `rd_row` y el proceso de generación de píxeles.

**Antes y después:**

```vhdl
-- Antes                                         -- Después
constant COLS : positive := 80;                  constant COLS : positive := 160;
constant ROWS : positive := 60;                  constant ROWS : positive := 120;
rd_row <= vcount / 8 when ...                    rd_row <= vcount / 4 when ...
if x1(2 downto 0) = "111" or                     if x1(1 downto 0) = "11" or
   y1(2 downto 0) = "111" then  -- rejilla          y1(1 downto 0) = "11" then
elsif row_data(to_integer(x1(9 downto 3))...     elsif row_data(to_integer(x1(9 downto 2))...
```

**Por qué es necesario cada cambio:**
1. **`COLS = 160`:** 640 px / 4 px por celda = 160 columnas. El genérico pasa a `life_core` y define el ancho de cada fila (`row_t`).
2. **`ROWS = 120`:** 480 px / 4 px = 120 filas, y así el arreglo `grid_t` tiene 120 renglones.
3. **`vcount / 4`:** cada fila del tablero ocupa ahora 4 líneas de video. Con `/8` solo se leerían las filas 0–59 y cada una se vería el doble de alta.
4. **`x1(9 downto 2)`:** la columna es x/4, o sea, quitar los 2 bits bajos. Quedan 8 bits (0–159). Antes eran 7 bits (x/8, 0–79), que no alcanzan para 160 columnas.
5. **Rejilla `"11"` en 2 bits:** la última línea de cada celda es donde x mod 4 = 3 (y lo mismo en y). Con `"111"` la rejilla seguiría saliendo cada 8 px y partiría mal las celdas.

**Ciclos de reloj (reloj de píxel de 25 MHz):**
- **Una generación:** en el estado `STEP` se calcula una fila por ciclo, así que son **ROWS = 120 ciclos** (+1 de aceptación en `IDLE`). Antes eran 60.
- **Llenado aleatorio:** en `RAND` entra un bit del LFSR por ciclo: **COLS × ROWS = 19 200 ciclos**. Antes eran 4 800.
- **¿Caben en el blanking vertical?** Sí. El blanking dura 45 × 800 = **36 000 ciclos** (1.44 ms). Los comandos se lanzan con `frame_tick` (inicio del blanking, `vcount = 480`). Una generación ocupa el 0.3 % del blanking. El llenado ocupa el 53 % (24 líneas, termina en la línea 504 de 525), así que el tablero nunca se modifica mientras se dibuja la parte visible.

**Recursos y temporización (reportes de Vivado después de la implementación):**

| Versión | LUTs | Registros | WNS (ns) |
|---|---|---|---|
| 80×60 (base) | 4 876 | 5 374 | 17.771 |
| 160×120 | 16 898 | 20 059 | 18.871 |

**Por qué crecen los registros (×3.7):** el tablero vive en flip-flops, un registro por celda. `grid` pasa de 80×60 = 4 800 a 160×120 = **19 200** registros. Además, `prev_row`, `first_row`, `rand_row` y `rd_row_data` miden `COLS` bits cada uno y pasan de 4×80 = 320 a 4×160 = 640. 19 200 + 640 = 19 840, y el resto (~220) son contadores de video, botones y TMDS, que casi no cambian. Las **LUTs crecen ×3.5** por la misma razón. `next_row` instancia 160 contadores de vecinas en vez de 80, y los multiplexores que eligen una fila (`grid(row)`, `grid(row+1)` y `grid(rd_row)` para el video) ahora escogen entre 120 filas de 160 bits: los MUXF7/F8 pasan de 1 695/245 a 7 713/3 370.

**WNS:** en ambas versiones sobra más de la mitad del periodo de 40 ns (25 MHz), así que la temporización se cumple con holgura. El WNS no bajó porque la ruta crítica cambió de lugar. En la base era el cable del reset hacia un serializador (21.6 ns casi todo de ruteo, 0 niveles de lógica). En 160×120 es `row` → mux de filas → `next_row` → `grid_reg` (20.8 ns, 8 niveles de lógica). Esta ruta sí es del tablero, pero el colocador la dejó un poco más corta que el cable del reset de la base. El costo real del tablero grande se ve en los recursos y en que la síntesis e implementación tardan más.

**Cómo se comprobó:** las celdas se ven de 4×4 px y caben 160×120 en la pantalla (_segundo X del video_). Además, el testbench con `COLS=160, ROWS=120` dio 200 generaciones sin errores contra el modelo de Python.

---

## Cambio 3: colores

**Qué se pidió:** cambiar la paleta de celdas vivas, celdas muertas y rejilla.

**Dónde:** `game_of_life_top.vhd`, constantes `COLOR_ALIVE`, `COLOR_DEAD` y `COLOR_GRID`.

**Antes y después:**

```vhdl
-- Antes
constant COLOR_ALIVE : std_logic_vector(23 downto 0) := x"30E060";
constant COLOR_DEAD  : std_logic_vector(23 downto 0) := x"101418";
constant COLOR_GRID  : std_logic_vector(23 downto 0) := x"000000";
-- Después
constant COLOR_ALIVE : std_logic_vector(23 downto 0) := x"FFB000";  -- ámbar
constant COLOR_DEAD  : std_logic_vector(23 downto 0) := x"1A1033";  -- morado oscuro
constant COLOR_GRID  : std_logic_vector(23 downto 0) := x"3A2A5C";  -- lila grisáceo
```

**Por qué funciona:** en la etapa 2 del pipeline de píxeles se elige una de las tres constantes según la posición y el estado de la celda, y se guarda en `rgb`. Al cambiar las constantes solo cambian los valores que entran a los codificadores TMDS. La lógica no cambia.

**Preguntas:**
- **Valores elegidos:** `COLOR_ALIVE = x"FFB000"`, `COLOR_DEAD = x"1A1033"`, `COLOR_GRID = x"3A2A5C"`.
- **Bits por canal TMDS:**
  - `rgb(23 downto 16)` → **rojo** → `enc_r` → canal 2 (`hdmi_d(2)`).
  - `rgb(15 downto 8)` → **verde** → `enc_g` → canal 1 (`hdmi_d(1)`).
  - `rgb(7 downto 0)` → **azul** → `enc_b` → canal 0 (`hdmi_d(0)`). Este canal también lleva HSYNC/VSYNC en `c` durante el blanking.

**Cómo se comprobó:** el monitor muestra las celdas vivas en ámbar sobre fondo morado oscuro con rejilla lila (_segundo X del video_).

---

## Cambio 4: regla HighLife

**Qué se pidió:** que una celda muerta también nazca con 6 vecinas (B36/S23).

**Dónde:** `life_core.vhd`, función `next_row`. Para que el testbench siga verificando el diseño, también se ajustó la misma regla en el modelo `scripts/check_life.py`.

**Antes y después:**

```vhdl
-- Antes (Conway B3/S23)
if n = 3 or (n = 2 and cur(c) = '1') then
-- Después (HighLife B36/S23)
if n = 3 or (n = 6 and cur(c) = '0') or (n = 2 and cur(c) = '1') then
```

**Por qué funciona:** `next_row` se sintetiza como 160 bloques combinacionales iguales, uno por columna. Cada bloque cuenta las 8 vecinas (`n`) y decide el siguiente estado. La nueva condición agrega un término: si la celda está muerta (`cur(c) = '0'`) y tiene exactamente 6 vecinas, nace. Las celdas vivas siguen sobreviviendo solo con 2 o 3. Por eso el término lleva `cur(c) = '0'`: así una celda viva con 6 vecinas sigue muriendo.

**Preguntas:**
- **B36/S23** significa *Born* (nace) con 3 o 6 vecinas y *Survives* (sobrevive) con 2 o 3. En cualquier otro caso la celda muere o sigue muerta.
- **Diferencia con Conway en el llenado aleatorio:** al arrancar de un llenado aleatorio (~50 % de celdas vivas), con HighLife las zonas densas generan nacimientos extra con 6 vecinas. Al principio la población baja más despacio: en la simulación, en la generación 10 quedaban 4 935 celdas con HighLife contra 3 826 con Conway. Desde la primera generación ya hay ~1 000 celdas distintas. Más adelante el tablero se apaga más que con Conway (308 contra 835 celdas en la generación 1 000) y aparecen estructuras propias de HighLife, como el *replicator*, que se copia a sí mismo en diagonal.

**Cómo se comprobó:** el testbench `tb_life_core` (100 generaciones desde el patrón y 100 desde un llenado aleatorio) da **0 errores** contra el modelo HighLife. Contra el modelo de Conway da 198 tableros distintos de 200, lo que confirma que la regla cambió. En el monitor, después de KEY2 (_segundo X del video_) _describir aquí lo que se vio en el monitor_.

---

## Cierre

La neta, lo que más nos costó fue el tablero de 160×120. Al principio creíamos que nomás era cambiar `COLS` y `ROWS`, pero no: si se te olvida ajustar la fila, la columna o la rejilla, la imagen sale estirada o repetida. Lo sacamos haciendo la cuenta de cuántos píxeles mide cada celda (640/160 = 480/120 = 4) y de ahí salieron todos los demás cambios. Antes de quemarlo en la tarjeta lo probamos en simulación para no andar adivinando.

También nos topamos con cosas que no esperábamos. Vivado no quería compilar cuando el proyecto estaba en una carpeta con una ruta muy larga y con espacios, y se arregló moviéndolo a una ruta corta. Además, con la regla HighLife el glider gun se desarma solito a los pocos segundos, así que para el video tuvimos que grabar justo después de presionar KEY1. Nuestro glider nuevo sí jala todo el tiempo. En general estuvo chido, porque entendimos cómo se guarda el tablero, cómo se calcula cada generación y cómo llega la imagen al monitor por HDMI.

---

### Cómo reproducir

1. Clona el repo y abre `game_of_life/game_of_life.xpr` en Vivado. Tip: ponlo en una ruta corta y sin espacios (por ejemplo `C:\fpga\`), porque si no Vivado puede tronar con un error de "Spawn failed".
2. Dale **Generate Bitstream** y espérate a que termine (tarda un rato porque el tablero es grande).
3. Abre **Hardware Manager → Open target → Auto Connect**, clic derecho en `xc7z020_1` → **Program Device** y elige el `.bit`. La tarjeta tiene que estar en modo JTAG.
4. Conecta un monitor por HDMI y listo: KEY1 carga el patrón con el glider, KEY2 llena al azar, KEY3 pausa y KEY4 cambia la velocidad.

Si prefieres no dar tantos clics, en la consola Tcl de Vivado puedes correr `set tag final; source <ruta>/game_of_life/scripts/build_reports.tcl` para compilar y sacar los reportes, y luego `scripts/program_board.tcl` para programar la tarjeta. Y si nomás quieres revisar la lógica sin tarjeta, `scripts/run_sim.sh` corre la simulación y la compara contra el modelo de Python (`scripts/check_life.py`).
