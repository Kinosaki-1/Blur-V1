--[[
  all the translated documentation pages (topics 1 to 18) for the 10 non-english
  languages in blur v1 (es, ru, hi, ro, zh, pt, de, tr, id, nl) , Docs.lua loads this
  automatically whenever a player switches language and clicks any '?' help button
]]
return {
	es = {
		overview = {title='1. Resumen y Configuración', summary='Estructura de Blur v1, Config.Settings, Whitelist, StreamingEnabled y BlurPools.', secs={
			{'Arquitectura y Carpetas', '- Workspace.Blur.Core: Paleta, Tema, Specs, PyroCatalog, LaserPresetCatalog, LocaleExtra/Docs y Bootstrap.\n- Stages.Main.Config.Settings: Lista blanca, nombre del show, autoguardado, haces e idioma.\n- Stages.Main.Rig: Luminarias, hoists, pirotecnia y fuegos.\n- Client BlurPools: Carpetas locales en cliente para proyectar gobos al suelo.'},
			{'Streaming y Captura de Mapa', 'Bootstrap aplica ModelStreamingMode = Persistent directo en los modelos de Rig sin crear contenedores extra. ServerHost guarda ReplicatedStorage.BlurMapSnapshot al inicio para el editor 3D.'},
		}, example={'Ejemplo Práctico: Configurar un Escenario Nuevo', '1. Abre Stages.Main.Config.Settings en Studio.\n2. Pon public = false, añade tu UserId a whitelist y activa autosave.\n3. Inicia Play, pulsa Enter Blur en Console_1 y guarda en Extras -> Archivo del Show.'}},
		rig = {title='2. Rig y Autodetección', summary='Numeración de luminarias, anatomía de la carpeta use y agrupador Reducer.', secs={
			{'Numeración y Autodetección', 'Coloca modelos numerados 1, 2, 3... dentro de Rig.main, Rig.hoist, Rig.pyro o Rig.fireworks:\n- use/lamps/beam o gobo -> Profile / Spot\n- use/lamp + motores pan/tilt -> Wash móvil (sin motores -> Par estático)\n- use/pixels con Beams -> Láser (con Lights -> Matriz LED)\n- use/screen o display -> Pantalla LED para GIFs.'},
			{'Reducer', 'ConsoleApp.Modules.Reducer agrupa matrices de píxeles densas para mantener FPS altos sin tocar el código.'},
		}, example={'Ejemplo Práctico: Agregar 8 Spots Móviles Nuevos', '1. Crea Rig.main.MySpot y numera 8 modelos del "1" al "8" de izquierda a derecha.\n2. Asegúrate de incluir use/lamps/beam y juntas pan/tilt.\n3. Al dar Play, MySpot aparece automáticamente en Seleccionar Luminarias.'}},
		canvas = {title='3. Lienzo, Pestañas y Páginas', summary='Diseña consolas 16x8 entre pestañas, 5 páginas, Extend/Duplicate y Temas.', secs={
			{'Cuadrícula 16x8 y Ventanas', 'Clic derecho y arrastra en celdas vacías para dibujar Pools, Faders, Playback, Timecode o Hoists. Clic derecho en la esquina superior izquierda de la ventana para Propiedades (Renombrar, Mover, Duplicar, Borrar).'},
			{'Pestañas, Páginas y Temas', 'Cada pestaña guarda hasta 5 páginas. En Extras -> Pantalla cambia entre Extender, Duplicar, Principal o Secundario. Extras -> Otros -> Temas configura fondos GIF y degradados del lienzo.'},
		}, example={'Ejemplo Práctico: Consola Doble Pantalla', '1. En Console_1 dibuja Grupos (8x4) y Playback en la Página 1.\n2. Pon Efectos y Colores en la Página 2 y selecciona Pantalla -> Extender para ver ambas páginas a la vez en Console_2.'}},
		select = {title='4. Selección y Editor 3D', summary='Elige luminarias, pinta el orden personalizado en 3D y combina varios modelos.', secs={
			{'Seleccionar Todo vs Editor 3D', '1. Pulsa Seleccionar Luminarias -> elige modelo y módulo.\n2. Elige "seleccionar todo" o "abrir editor".\n3. En el Editor 3D orbita con clic derecho, vuela con WASD + Q/E sobre BlurMapSnapshot y pinta los círculos grises (se vuelven blancos del 1 al N).'},
			{'Mezclar Varios Modelos Activos', 'Si ya tienes luminarias activas, el menú desbloquea "agregar todo" y "agregar con editor" para sumar Washes o Pars antes de guardar Grupos.'},
		}, example={'Ejemplo Práctico: Barrido del Centro Hacia Afuera', '1. Abre Seleccionar Luminarias -> profile -> main -> Abrir Editor.\n2. Pinta primero los focos centrales #4 y #5 (1, 2) y luego hacia los extremos #1 y #8.\n3. Acepta y lanza un Efecto con Fase 0..360: la onda irradiará desde el centro.'}},
		groups = {title='5. Crear y Combinar Grupos', summary='Guarda selecciones reutilizables, combina Grupos con Shift/Ctrl y edita miembros.', secs={
			{'Guardar y Editar Grupos', 'Con luminarias activas, pulsa "+" en una ventana de Grupos, marca los bloques deseados y guarda. Clic derecho -> Editar compara nuevas selecciones con las actuales.'},
			{'Combinar Varios Grupos', '- Clic normal en un Grupo reemplaza tu selección.\n- Mantén Shift (o Ctrl) y haz clic en otros Grupos para SUMARLOS a tu selección activa.\n- Luego pulsa "+" en otro slot para guardar la combinación maestra.'},
		}, example={'Ejemplo Práctico: Combinar Spots Izq + Der + Wash', '1. Guarda "Spots L" y "Spots R" por separado.\n2. Haz clic en "Spots L", mantén Shift y haz clic en "Spots R", luego añade Pars con "agregar todo".\n3. Guarda en "+" como "Frente Completo" para aplicar efectos sincronizados solo a ese conjunto.'}},
		encoders = {title='6. Encoders y Atributos', summary='Ruedas de control, 4 categorías, Locate, Follow y bloqueo de fondo.', secs={
			{'Categorías y Ruedas', 'Intensidad (dim, strobo, RGB/hue), Óptica (iris, gobo, giro, zoom), Posición (pan, tilt, altura) y Dinámica (velocidades). Arrastra las ruedas o usa Default/High/Low.'},
			{'Locate, Follow y Seguridad', 'Locate enciende el haz en blanco al 100%. Follow permite seguir jugadores o partes. Al abrir Encoders se bloquean los clics tras el panel.'},
		}, example={'Ejemplo Práctico: Apuntar al Público y Guardar Posición', '1. Selecciona tu grupo de Profiles y abre Encoders -> Ubicar (Locate).\n2. Ajusta Tilt hacia el público y cierra Zoom en Óptica; pulsa "+" en Posición con fade 1.2s.'}},
		tricks = {title='7. Trucos (Fase y Simetría)', summary='Subdivisión simétrica sin sobrescribir presets: Highlight, Grupos, Bloques, Alas y Align.', secs={
			{'Grupos, Bloques, Alas y Align', '- Grupos (N): repite patrón cada N focos.\n- Bloques (N): sincroniza N vecinos.\n- Alas (N): divide en grupos espejo (-N invierte también la onda).\n- Align (<, >, ><, <>, -><, -<>): abanica valores en abanico simétrico o lineal.'},
			{'Highlight y Shuffle', 'Highlight aísla en blanco para apuntar sin perder datos; Shuffle mezcla el orden y Circular rota índices.'},
		}, example={'Ejemplo Práctico: Abanico Pan Simétrico en X', '1. Selecciona 8 Wash -> Encoders -> Trucos -> Alas = 2 y Align = <>.\n2. Vuelve a Atributos -> Pan y gira +25: los 4 izquierdos y 4 derechos cruzan en espejo hacia el centro.'}},
		color_spectrum = {title='8. Panel de Color (8 Ranuras) y Espectro', summary='Diseñador unificado de 1..8 colores en pastel, 5 modos y rueda HSV.', secs={
			{'Diseñador de 8 Ranuras (+ y Editar)', 'Pulsa las ranuras 1..8 (clic derecho borra una ranura); siempre se ordenan de menor a mayor creando círculos pastel limpios. Modos: alinear (degradado), en pares, impar, par o bloques.'},
			{'Ventana Espectro', 'Usa la rueda HSV en vivo con filtros Todos, Impar, Par, Izquierda, Derecha o Píxel.'},
		}, example={'Ejemplo Práctico: Reparto Tricolor para Drop EDM', '1. En Color "+", pon Cian en 1, Blanco en 3 y Magenta en 7.\n2. Selecciona modo "bloques" abajo y acepta: cada bloque de focos alternará los 3 colores limpios.'}},
		effects = {title='9. Efectos, Ondas y Presets', summary='16 formas de onda por grupo, enlace a BPM, escala Relativa/Absoluta y modos de disparo.', secs={
			{'16 Formas y Parámetros', 'Solo afecta al Grupo elegido. Formas: sine, cosine, wavy, pwm, bump, ramp+, ramp-, phase 1..3, swing y random. Ajusta Ancho, Dirección, Rebote, Fase (0..360) y Escala (Absoluta o Relativa).'},
			{'BPM y Modos de Disparo', 'Enlaza BPM a un fader vivo. Clic derecho en cualquier efecto para configurar Toggle, Hold, Flash, On/Off o Fade, o elige "+ -> Presets".'},
		}, example={'Ejemplo Práctico: Onda Dimmer del Centro a Extremos', '1. Selecciona tu Grupo de Profiles -> Efectos "+" -> Custom.\n2. Atributo = dim, Forma = sine, Ancho = 40, Fase = 0..360, Alas = 2, BPM = 128, Escala = Relativa.'}},
		steps = {title='10. Pasos (Macros Temporizados)', summary='Secuencias ADSR de un solo disparo con Wait, Attack, Dwell, Decay y Revert.', secs={
			{'Step vs Efecto', 'Los Efectos ciclan sin fin; Step lanza secuencias con envolvente Attack -> Dwell -> Decay y revierte al estado base al terminar.'},
			{'Entradas y Uso', 'Ideal para golpes de blinders, estrobos puntuales y apagones sincronizados sin sobrescribir la escena base.'},
		}, example={'Ejemplo Práctico: Golpe Seco de Blinders', '1. Selecciona Blinders -> Pasos "+" -> Entrada 1: dim (0 -> 100), Attack = 0.04s, Dwell = 0.2s, Decay = 0.55s, Revert = Sí, Disparo Único = Sí.\n2. Asigna la barra espaciadora por clic derecho -> Atajo.'}},
		gobos = {title='11. Gobos, Calcos, Zoom e Iris', summary='Anillos geométricos, calcos, dibujo libre, Zoom vs Iris y Raycast individual.', secs={
			{'Gobos Geométricos y Calcos', 'Slots 0..15 proyectan anillos (Tri, Quad, Octo, Corona) con Giro. Calcos integrados y el Pad "+" permiten proyectar imágenes o dibujar estrellas/formas.'},
			{'Zoom vs Iris y Raycast', 'Zoom abre el cono total del haz; Iris cierra o abre el radio de cada punto (5..100%). Raycast Individual en Acerca está apagado por defecto para máximo FPS en +100 focos.'},
		}, example={'Ejemplo Práctico: Túnel Giratorio Nítido', '1. Selecciona Profiles -> Gobo Octo (o dibuja una estrella en "+").\n2. En Óptica pon Giro = 35, Zoom = 80 e Iris = 25% para haces finos en el aire.'}},
		textures = {title='12. Texturas de Haz y Haces Propios', summary='Aplica patrones deslizantes (Wrap, Stretch, Static) o crea texturas nuevas.', secs={
			{'Uso y Creación', 'Pulsa cualquier textura con Profiles, Wash o Láseres seleccionados. En "+" -> Crear Haz Personalizado define Nombre*, ID Textura*, Modo, Velocidad, Brillo, Ancho, Emisión e Influencia.'},
		}, example={'Ejemplo Práctico: Rayos de Plasma Rápidos', '1. En Textura "+" -> Crear Haz -> introduce ID de franja vertical.\n2. Usa Wrap, Velocidad = 3.0, LightEmission = 1, Brillo = 6 y aplícalo sobre Láseres y Profiles.'}},
		lasers = {title='13. Láseres (150 Presets y Frames)', summary='150 efectos en 12 categorías, editor cuadro por cuadro con interpolación y control por unidad.', secs={
			{'Presets y Editor Frame-by-Frame', 'Con Láseres seleccionados, Efectos "+" muestra Presets (150 efectos) y Cuadro por Cuadro. Muestra patrones de 15 haces en modelos de 12 y rellena cuadros intermedios suaves automáticamente.'},
			{'Ajustes por Unidad', 'En Extras -> Otros -> Láseres cambia de unidad, ajusta Longitud del Haz, activa/desactiva haces 1..16 y Blackout.'},
		}, example={'Ejemplo Práctico: Barrido Personalizado a 18 FPS', '1. Selecciona tu Grupo Láser -> Efectos "+" -> Frame by Frame.\n2. Crea Frame 1 (abajo) y Frame 2 (arriba), pulsa Auto-Interpolar, fija 18 FPS y Loop = Sí.'}},
		gifs = {title='14. Pantallas y Creación de GIFs', summary='Convierte spritesheets de Roblox en animaciones LED por grupos de pantallas.', secs={
			{'Parámetros del Spritesheet', 'Introduce Nombre*, ID de Imagen*, FPS, FPR (columnas por fila), Frames totales y Filas (o Auto). Para hojas con márgenes exactos define Ancho y Alto en píxeles.'},
			{'Grupos de Pantallas', 'Clic derecho en un slot GIF -> Grupo Objetivo de Pantalla para asignarlo a pantallas concretas. Múltiples grupos reproducen GIFs distintos a la vez.'},
		}, example={'Ejemplo Práctico: Crear Visual LED de Hoja 4x4', '1. Sube una imagen 4x4 (16 cuadros) a Roblox y copia su ID.\n2. GIF "+" -> "+": Nombre = "GridLoop", FPR = 4, Frames = 16, FPS = 20.\n3. Clic derecho -> Grupo Objetivo -> elige "Pantalla Central" y pulsa para reproducir.'}},
		hoists = {title='15. Polipastos (Hoists) y Truss Físico', summary='Motores Rig.hoist con inclinación física asimétrica, límites y automatización.', secs={
			{'Inclinación Real con 2 Motores', 'Al bajar el hoist izquierdo manteniendo arriba el derecho, el truss físico se inclina con suavidad sin romper soldaduras ni despegar focos.'},
			{'Grupos, Posiciones y Efectos', 'Guarda grupos de hoists, controla Altura en Encoders, guarda Posiciones con fade lento o aplica ondas Sine.'},
		}, example={'Ejemplo Práctico: Truss Central Inclinado', '1. Selecciona Hoist #1 y baja Altura a -10 dejando #2 en 0.\n2. Guarda la posición "Inclinado" con Fade = 2.5s y guarda otro en 0 como "Nivel".'}},
		pyro = {title='16. Pirotecnia y Fuegos Artificiales', summary='Chispas frías, llamas, CO2, confeti y carcasas dibujadas en 2D con modos Hold/Pulse.', secs={
			{'Categorías y Modos de Disparo', 'Soporta Rig.pyro plano o por carpetas (Chispas, Llamas, CO2, Niebla, Confeti). Modos: ON/OFF, HOLD (mientras mantienes pulsado), PULSE (ráfaga medida) o RAND + Altura y Color.'},
			{'Fuegos Artificiales y Dibujo 2D', 'Elige carcasas clásicas (Sauce Dorado, Peonía, Anillo Saturno) o dibuja corazones/estrellas ajustando Altitud, Velocidad, Estrellas, Gravedad y Crackle.'},
		}, example={'Ejemplo Práctico: Chorros CO2 en Hold + Corazón', '1. Selecciona CO2 -> Piro "+" -> Geyser -> Modo HOLD, Altura = 1.4 -> asigna tecla "G".\n2. Fuegos "+" -> Dibujo -> sello Corazón, Crackle = Sí, Altitud = 95 -> Probar Lanzamiento.'}},
		faders = {title='17. Faders, Playbacks y Showfiles', summary='Enlaces reactivos .../Ventana/Slot, colas Playback, ARM->REC Timecode, Idiomas y Guardado.', secs={
			{'Faders, Reloj y Playback', 'Usa Read (Buscar) en Efectos/Pasos para leer faders en vivo (ej. .../Velocidad/Dim). Playback ejecuta listas secuenciales (Go/Back) con fade propio. Reloj aplica hora al soltar el deslizador.'},
			{'Grabación, Historial, Deshacer e Idiomas', 'Record (ARM -> REC) graba acciones reales en Timecode. Show File ofrece 10 instantáneas DataStore + autoguardado; Oops deshace 15 pasos; Idioma cambia todo por usuario entre 11 idiomas.'},
		}, example={'Ejemplo Práctico: Controlar BPM Vivo desde un Fader', '1. Crea un Fader llamado "Tempo" de 60 a 180.\n2. Edita tu efecto -> pulsa BPM -> Lupa -> selecciona "Tempo": mover el fader acelera la pista al instante.'}},
		migration = {title='18. Importador Legacy Kit y Licencia GPL-3.0', summary='Migración bajo demanda desde Legacy Kit en pestañas de 3 páginas y entrega GPL-3.0.', secs={
			{'Importador Sin Dependencias', 'Blur arranca limpio. Al pulsar "Importar Legacy Kit" en Acerca, lee tu show de Legacy Kit y genera 1 pestaña por luminaria con 3 páginas (Principal, FX/Macros y Color/Espectro) + atajos.'},
			{'Licencia Libre GNU GPL-3.0', 'Código completo sin ofuscar. Cada botón "?" en cualquier editor salta directo a esta guía con su ejemplo práctico.'},
		}, example={'Ejemplo Práctico: Migrar Show de Legacy Kit a Blur', '1. Coloca Legacy Kit y Blur en Workspace e inicia Play.\n2. Extras -> Acerca -> Importar Legacy Kit.\n3. Guarda tu Showfile, mueve tus luces a Blur.Rig y borra el kit viejo.'}},
	},
	ru = {
		overview = {title='1. Обзор и настройка', summary='Структура Blur v1, Config.Settings, белый список, стриминг и BlurPools.', secs={
			{'Архитектура и папки', '- Workspace.Blur.Core: Палитра, темы, спецификации, каталоги лазеров и пиро, локализация, Bootstrap.\n- Stages.Main.Config.Settings: Доступ (whitelist), имя шоу, автосохранение, лучи и язык.\n- Stages.Main.Rig: Приборы, лебёдки, пиротехника и фейерверки.\n- Клиентская папка BlurPools: Локальные плоскости на полу для проекции гобо и света.'},
			{'Стриминг, снимок карты и доступ', 'Bootstrap задаёт ModelStreamingMode = Persistent прямо на моделях в Rig без лишних обёрток. ServerHost кэширует сцену в ReplicatedStorage.BlurMapSnapshot для 3D-редактора.'},
		}, example={'Практический пример: Первый запуск площадки', '1. Откройте Stages.Main.Config.Settings в Studio.\n2. Поставьте public = false, добавьте UserId в whitelist и включите autosave.\n3. Запустите Play, нажмите Enter Blur на Console_1 и сохраните шоу в Меню -> Шоу-файл.'}},
		rig = {title='2. Риг и автопоиск', summary='Нумерация 1..N, структура папки use, автоопределение и Reducer.', secs={
			{'Правила нумерации и папка use', 'Поместите пронумерованные модели 1, 2, 3... в Rig.main, Rig.hoist, Rig.pyro или Rig.fireworks:\n- use/lamps/beam или gobo -> Profile / Spot\n- use/lamp + моторы -> Moving Wash (без моторов -> Par)\n- use/pixels с Beams -> Лазер (с Lights -> LED матрица)\n- use/screen или display -> GIF-экран.'},
			{'Reducer (оптимизация света)', 'ConsoleApp.Modules.Reducer объединяет плотные матрицы светильников для стабильного FPS.'},
		}, example={'Практический пример: Добавление 8 новых спотов', '1. Создайте Rig.main.MySpot и положите 8 моделей с именами от "1" до "8".\n2. Проверьте наличие use/lamps/beam и моторов Pan/Tilt.\n3. В игре MySpot сам появится в меню Выбор приборов.'}},
		canvas = {title='3. Холст, вкладки и страницы', summary='Сетка 16x8, 5 страниц на вкладку, режимы экрана Extend/Duplicate и темы.', secs={
			{'Сетка 16x8 и окна', 'Зажмите ПКМ и проведите по пустым ячейкам, чтобы нарисовать окно. ПКМ по заголовку окна (левый верх) открывает Свойства: имя, цвет, перенос, дубликат и удаление.'},
			{'Вкладки, страницы и темы', 'До 5 страниц на вкладку. В Меню -> Экран выбирайте Extend (независимые экраны), Duplicate, Primary или Secondary. В Другое -> Темы настраивайте обои, GIF-фоны и градиенты.'},
		}, example={'Практический пример: Двухэкранный пульт', '1. На странице 1 Console_1 разместите Группы и Плейбеки.\n2. На странице 2 создайте Эффекты и Цвета, включите Extend -> Console_2 откроет 2-ю страницу отдельно!'}},
		select = {title='4. Отбор и 3D-редактор макета', summary='Выбор приборов, покраска порядка срабатывания в 3D и смешивание типов.', secs={
			{'Выбор всего против 3D-редактора', '1. Нажмите Выбор приборов -> прибор и модуль.\n2. Выберите "выбрать всё" или "открыть редактор".\n3. В 3D-редакторе крутите камеру ПКМ, летайте на WASD + Q/E и кликайте по серым кружкам: они становятся белыми в порядке 1, 2, 3...'},
			{'Объединение разных приборов в одном отборе', 'Когда хоть один прибор уже выбран, в меню появляются кнопки "добавить всё" и "добавить через редактор", чтобы смешать Profiles + Washes + Pars.'},
		}, example={'Практический пример: Волна из центра к краям', '1. Откройте Выбор приборов -> profile -> main -> Открыть редактор.\n2. Отметьте сначала средние приборы #4 и #5 (номера 1, 2), затем к краям #1 и #8.\n3. Примите и запустите эффект с фазой 0..360: волна пойдёт из центра!'}},
		groups = {title='5. Создание и объединение групп', summary='Сохранение групп, слияние нескольких групп через Shift/Ctrl и редактирование.', secs={
			{'Сохранение и перезапись групп', 'Выбрав приборы, нажмите "+" в окне Групп и отметьте галочками нужные блоки. ПКМ -> Изменить показывает новые и текущие приборы рядом.'},
			{'Объединение нескольких групп вместе', '- Обычный ЛКМ по группе заменяет выбор.\n- Удерживайте Shift или Ctrl и нажимайте другие группы, чтобы ДОБАВИТЬ их в текущий отбор!\n- Затем нажмите "+" в пустом слоте, чтобы сохранить общую мастер-группу.'},
		}, example={'Практический пример: Слияние левых/правых спотов и заливки', '1. Сохраните группы "Spots L" и "Spots R".\n2. Нажмите "Spots L", зажмите Shift и нажмите "Spots R", добавьте Pars через Выбор приборов.\n3. Сохраните через "+" как "Вся авансцена": эффекты будут работать только на этом наборе.'}},
		encoders = {title='6. Энкодеры и атрибуты', summary='Колёса параметров, 4 вкладки атрибутов, Locate, Follow и блокировка фона.', secs={
			{'Вкладки параметров', 'Яркость (dim, shutter, HSV/RGB), Оптика (iris, gobo, вращение, zoom), Позиция (pan, tilt, высота) и Динамика (скорости). Крутите колёса или жмите Default/High/Low.'},
			{'Locate, Follow и защита кликов', 'Locate включает белый луч 100%. Follow наводит лучи на игроков/объекты. Панель энкодеров блокирует случайные нажатия по окнам позади неё.'},
		}, example={'Практический пример: Наведение в зал и запись позиции', '1. Выберите группу Profiles, откройте Энкодеры -> Найти (Locate).\n2. Направьте Tilt в зал, сузьте Zoom в Оптике и сохраните "+" в окно Позиций с фейдом 1.2с.'}},
		tricks = {title='7. Эффекты отбора (Трюки)', summary='Неразрушающее распределение: Highlight, Группы, Блоки, Крылья, Выровн. и Перемешать.', secs={
			{'Группы, Блоки, Крылья и Align', '- Группы (N): повторяет рисунок каждые N приборов.\n- Блоки (N): объединяет N соседей в один шаг.\n- Крылья (N): зеркально делит сцену (-N ещё и инвертирует волну).\n- Align (<, >, ><, <>, -><, -<>): веерно распределяет pan/tilt/dim.'},
			{'Highlight, Перемешать и По кругу', 'Highlight включает белый тест без перезаписи сцен; Shuffle и Circular меняют порядок.'},
		}, example={'Практический пример: Зеркальный веер Pan крест-накрест', '1. Выберите 8 Wash -> Энкодеры -> Трюки -> Крылья = 2, Align = <>.\n2. На вкладке Атрибуты поверните Pan +25: левая и правая половины скрестятся симметрично.'}},
		color_spectrum = {title='8. Палитра цветов (8 слотов) и Спектр', summary='Единый редактор на 1..8 слотов с круговыми долями, 5 режимов и круг спектра.', secs={
			{'Редактор на 8 слотов (+ и Изменить)', 'Нажимайте слоты 1..8 для цвета (ПКМ очищает слот); цвета всегда сортируются по возрастанию номера слота и рисуют чистый круговой сектор. Режимы: выровнять, парами, нечёт, чёт, блоки.'},
			{'Окно Спектра', 'Круг HSV перекрашивает приборы в реальном времени по Всем, Чёт/Нечёт, Лево/Право или Пикселям.'},
		}, example={'Практический пример: Трёхцветный сплит для EDM-дропа', '1. В окне Цвета "+" поставьте Голубой в слот 1, Белый в 3, Пурпурный в 7.\n2. Выберите режим "блоки" и примите: LED-бары разобьются на 3 чёткие цветовые зоны.'}},
		effects = {title='9. Эффекты, волны и пресеты', summary='16 математических форм волны, привязка BPM, фаза, масштаб и режимы срабатывания.', secs={
			{'16 волн и параметры слоёв', 'Действует строго на выбранную группу. Формы: sine, cosine, wavy, pwm, bump, ramp+, ramp-, phase 1..3, swing, random. Настраивайте Ширину, Направление, Bounce, Фазу (0..360) и Масштаб (Абс./Отн.).'},
			{'BPM и триггеры', 'Привязывайте BPM к фейдеру. ПКМ по эффекту задаёт Toggle, Hold, Flash, On/Off или Fade, либо выбирайте готовые Пресеты.'},
		}, example={'Практический пример: Волна яркости от центра', '1. Выберите группу Profiles -> Эффекты "+" -> Custom.\n2. Dimmer, Sine, Ширина = 40, Фаза = 0..360, Крылья = 2, BPM = 128, Масштаб = Отн.'}},
		steps = {title='10. Шаги (Тайм-макросы)', summary='Одноразовые ADSR-секвенции с Wait, Атакой, Удержанием, Спадом и возвратом.', secs={
			{'Step против Effect', 'Эффекты крутятся бесконечно; Шаги проигрывают точную огибающую Attack -> Dwell -> Decay и при включённом Revert возвращают прежний свет.'},
			{'Секвенции и применение', 'Идеально для ударных вспышек блайндеров, коротких строб-подъёмов и синхронных затемнений.'},
		}, example={'Практический пример: Удар блайндеров на бит', '1. Выберите блайндеры -> Шаги "+" -> dim (0 -> 100).\n2. Attack = 0.04с, Dwell = 0.2с, Decay = 0.55с, Revert = Вкл, Один цикл = Вкл -> привяжите к Пробелу.'}},
		gobos = {title='11. Гобо, декали, зум и ирис', summary='Геометрические кольца, декали, рисование от руки, Zoom vs Iris и Raycast.', secs={
			{'Кольца, декали и рисование', 'Слоты 0..15 проецируют чёткие кольца (Tri, Quad, Octo, Crown) с вращением. Декали и кнопка "+" позволяют загружать текстуры или рисовать свои фигуры.'},
			{'Zoom против Iris и Raycast', 'Zoom меняет общий угол луча, Iris регулирует диаметр отдельных точек (5..100%). Индивидуальный Raycast (в окне О программе) по умолчанию выкл для 100+ приборов без лагов.'},
		}, example={'Практический пример: Вращающийся лучевой туннель', '1. Выберите Profiles -> Гобо Octo (или нарисуйте звезду).\n2. В Оптике поставьте Spin = 35, Zoom = 80 и уменьшите Iris до 25% для узких чётких лучей.'}},
		textures = {title='12. Текстуры лучей и свои лучи', summary='Режимы Wrap, Stretch, Static для профилей, wash и лазеров + свой конструктор.', secs={
			{'Наложение и создание', 'Выбрав приборы с лучами, нажмите текстуру. Через "+" -> Создать свой луч настройте ID текстуры*, Режим, Скорость, Яркость, Ширину и Свечение.'},
		}, example={'Практический пример: Бегущие плазменные лучи', '1. В окне Текстур "+" -> свой луч -> укажите ID полосатой текстуры.\n2. Режим Wrap, Скорость = 3.0, Emission = 1 -> примените к лазерам и спотам.'}},
		lasers = {title='13. Лазеры (150 пресетов и кадры)', summary='150 пресетов, покадровый редактор с авто-промежутками и управление по юнитам.', secs={
			{'150 пресетов и Покадровый редактор', 'При выборе лазеров в Эффектах "+" появляются Пресеты (150 эффектов) и Покадрово. 15-лучевые шоу плавно ложатся на 12 лучей, а авто-интерполяция дорисовывает движение между кадрами.'},
			{'Управление юнитами', 'В Другое -> Лазеры меняйте активный юнит, длину лучей, отдельные лучи 1..16 и Blackout.'},
		}, example={'Практический пример: Плавный веер на 18 FPS', '1. Выберите группу лазеров -> Эффекты "+" -> Покадрово.\n2. Задайте Кадр 1 (низко) и Кадр 2 (высоко), нажмите авто-интерполяцию, 18 FPS и Loop.'}},
		gifs = {title='14. Экраны и создание GIF', summary='Нарезка спрайтшитов Roblox на кадры (FPR/Frames/Rows) и запуск на группах экранов.', secs={
			{'Настройка спрайтшита', 'Укажите Имя*, ID картинки*, FPS, FPR (кадров в строке), Всего кадров и Строк (или Auto). Для точной резки с отступами задайте Width и Height в пикселях.'},
			{'Целевые группы экранов', 'ПКМ по слоту GIF -> Целевая группа экранов привязывает GIF к нужной стене. Разные группы экранов могут крутить разные GIF одновременно.'},
		}, example={'Практический пример: Запуск сетки 4x4 на центральный LED', '1. Загрузите спрайтшит 4x4 (16 кадров) в Roblox.\n2. В GIF "+" -> "+": Имя = "WaveGrid", FPR = 4, Кадры = 16, FPS = 20.\n3. ПКМ -> выберите группу "Main LED" и нажмите для запуска.'}},
		hoists = {title='15. Лебёдки и физика наклона ферм', summary='Независимый наклон ферм двумя моторами Rig.hoist, группы и волны.', secs={
			{'Физический наклон 2 лебёдками', 'Если опустить левую лебёдку, оставив правую наверху, ферма плавно и реалистично наклоняется без обрыва сварки.'},
			{'Группы, позиции и волны', 'Сохраняйте группы лебёдок, задавайте Высоту в Энкодерах, записывайте наклонные Позиции с плавным фейдом или запускайте Sine-эффекты.'},
		}, example={'Практический пример: Асимметричный наклон фермы', '1. Выберите Лебёдку #1 и опустите Высоту до -10, оставив #2 на 0.\n2. Сохраните Позицию "Tilt" с фейдом 2.5с и точку возврата на 0.'}},
		pyro = {title='16. Пиротехника и фейерверки', summary='Холодные искры, пламя, CO2, конфетти и рисованные салюты с режимами Hold/Pulse.', secs={
			{'Категории пиро и режимы пуска', 'Поддержка Rig.pyro (Искры, Пламя, CO2, Туман, Конфетти). Режимы: ON/OFF, HOLD (пока держишь), PULSE (таймер), RAND + Высота и Цвет.'},
			{'Салюты и рисование форм в 2D', 'Запускайте готовые залпы или рисуйте сердца/звёзды в редакторе с настройкой Высоты, Скорости, Звёзд, Гравитации и Crackle.'},
		}, example={'Практический пример: Струи CO2 по Hold и залп Сердце', '1. Выберите CO2 -> Пиро "+" -> Cryo Geyser, режим HOLD -> клавиша "G".\n2. Фейерверк "+" -> Рисование -> штамп Сердце, Crackle = Вкл -> Тестовый запуск.'}},
		faders = {title='17. Фейдеры, плейбеки и шоу', summary='Реактивные пути .../Окно/Слот, списки кью, запись ARM->REC, часы и языки.', secs={
			{'Фейдеры, Часы и Плейбеки', 'Через поиск (Read) привязывайте параметры эффектов прямо к фейдерам (например .../Speed/Dim). Плейбеки ведут список кью Go/Back. Часы применяются при отпускании ползунка.'},
			{'Запись, история, отмена и языки', 'Record (ARM -> REC) пишет действия в таймкод. 10 версий в DataStore, 15 шагов Отмены (Oops) и 11 индивидуальных языков для каждого оператора.'},
		}, example={'Практический пример: Управление темпом BPM с фейдера', '1. Создайте фейдер "Tempo" с диапазоном 60..180.\n2. В редакторе Эффекта нажмите BPM -> Поиск -> выберите "Tempo": движение ползунка сразу меняет скорость сцены.'}},
		migration = {title='18. Импорт Legacy Kit и лицензия GPL-3.0', summary='Импорт старого Legacy Kit в 3-страничные вкладки и памятка по GPL-3.0.', secs={
			{'Импорт без лишних связей', 'Blur работает без Legacy Kit. По нажатию "Импорт Legacy Kit" в окне О программе переносятся приборы (по 3 страницы на вкладку: Главная, Эффекты, Цвет) и клавиши.'},
			{'Открытый код GNU GPL-3.0', 'Весь код открыт и не обфусцирован. Каждая кнопка "?" в редакторах сразу открывает нужный раздел этой справки.'},
		}, example={'Практический пример: Перенос шоу из Legacy Kit в Blur', '1. Поместите Legacy Kit рядом с Blur в Workspace и запустите Play.\n2. Откройте Меню -> О программе -> Импорт Legacy Kit.\n3. Сохраните шоу-файл, перенесите модели в Blur.Rig и удалите старый Legacy Kit.'}},
	},
	hi = {
		overview = {title='1. परिचय और सेटअप', summary='Blur v1 संरचना, Config.Settings, व्हाइटलिस्ट, StreamingEnabled और मैप स्नैपशॉट।', secs={
			{'फ़ोल्डर संरचना', '- Workspace.Blur.Core: पैलेट, थीम, स्पेक्स, लेज़र, पायरो और भाषा डेटा।\n- Config.Settings: व्हाइटलिस्ट, शो का नाम, ऑटोसेव और बीम सेटिंग्स।\n- Stages.Main.Rig: मुख्य लाइट्स, होइस्ट, पायरो और आतिशबाज़ी।'},
			{'स्ट्रीमिंग व मैप स्नैपशॉट', 'StreamingEnabled पर Bootstrap सीधे Rig पर Persistent सेट करता है। ServerHost स्टार्टअप पर ReplicatedStorage.BlurMapSnapshot बनाता है ताकि 3D लेआउट बिना एक्स्ट्रा पार्ट्स के दिखे।'},
		}, example={'उदाहरण: नया स्टेज सेटअप', '1. Studio में Config.Settings खोलें।\n2. public = false करके अपना UserId व्हाइटलिस्ट में जोड़ें और autosave चालू करें।\n3. Play दबाएँ और Show File से सेव करें।'}},
		rig = {title='2. रिग और ऑटो-पहचान', summary='1..N नंबरिंग, use फ़ोल्डर नियम और Reducer लाइट बैचिंग।', secs={
			{'ऑटो-पहचान के नियम', 'Rig.main/hoist/pyro में 1, 2, 3... नाम से मॉडल रखें। Blur use फ़ोल्डर से पहचानता है: use/lamps/beam (प्रोफाइल), use/lamp (वॉश/पार), use/pixels (लेज़र/पिक्सेल), use/screen (GIF डिस्प्ले)।'},
			{'Reducer', 'ConsoleApp.Modules.Reducer घनी पिक्सेल लाइट्स को बैच करके FPS स्मूथ रखता है।'},
		}, example={'उदाहरण: 8 नए स्पॉट्स जोड़ना', '1. Rig.main.MySpot फ़ोल्डर में "1" से "8" तक 8 लाइट्स रखें।\n2. हर मॉडल में use/lamps/beam और Pan/Tilt जोड़ें।\n3. Play में Select Fixtures खोलते ही MySpot दिख जाएगा।'}},
		canvas = {title='3. कैनवास, टैब और पेज', summary='16x8 ग्रिड पर विंडो बनाना, 5 पेज, स्क्रीन मोड और थीम्स।', secs={
			{'16x8 ग्रिड और विंडो', 'खाली ग्रिड पर राइट-क्लिक कर ड्रैग करने से नई विंडो बनती है। किसी विंडो के टॉप-लेफ्ट पर राइट-क्लिक करके नाम, रंग, आकार या जगह बदलें।'},
			{'टैब, पेज और स्क्रीन मोड', 'हर टैब में 5 पेज होते हैं। Viewport से Extend/Duplicate चुनें और Other -> Themes से बैकग्राउंड व ग्रेडिएंट बदलें।'},
		}, example={'उदाहरण: 2-स्क्रीन ऑपरेटर सेटअप', '1. Console_1 पेज 1 पर ग्रुप व प्लेबैक रखें।\n2. पेज 2 पर इफ़ेक्ट/रंग रखें और Viewport में Extend चुनें ताकि Console_2 पर पेज 2 खुले।'}},
		select = {title='4. चयन और 3D लेआउट एडिटर', summary='Select Fixtures से फिक्सचर चुनें, 3D में क्रम पेंट करें और कई प्रकार मिलाएँ।', secs={
			{'3D लेआउट एडिटर', 'Select Fixtures -> मॉडल व मॉड्यूल चुनें -> Launch Editor। राइट-ड्रैग से घुमाएँ, WASD+Q/E से उड़ें, और ग्रे गोलों को क्रम (1, 2, 3...) में सफेद पेंट करें।'},
			{'कई फिक्सचर मिलाना', 'कुछ लाइट्स चुनी होने पर "add everything" और "add via editor" विकल्प दिखते हैं जिनसे अलग-अलग मॉडल मिलाए जा सकते हैं।'},
		}, example={'उदाहरण: सेंटर-आउट पेंट ऑर्डर', '1. Select Fixtures -> profile -> main -> Launch Editor खोलें।\n2. पहले बीच की #4, #5 चुनें फिर बाहर #1, #8 की तरफ़ जाएँ।\n3. इफ़ेक्ट चलाने पर लहर बीच से बाहर फैलेगी।'}},
		groups = {title='5. ग्रुप बनाना और मिलाना', summary='चयन सेव करें, Shift/Ctrl से एक से अधिक ग्रुप जोड़ें और एडिट करें।', secs={
			{'ग्रुप बनाना व एडिट करना', 'चयन करने के बाद Group विंडो में "+" दबाएँ और नाम लिखें। राइट-क्लिक -> Edit से पुराने और नए चयन की तुलना करें।'},
			{'ग्रुप्स को मिलाना (Combine)', '- सामान्य क्लिक पिछला चयन बदल देता है।\n- Shift या Ctrl दबाकर दूसरे ग्रुप पर क्लिक करने से वे जुड़ जाते हैं!\n- जुड़े हुए ग्रुप्स को "+" दबाकर एक मास्टर ग्रुप बना लें।'},
		}, example={'उदाहरण: Left Spots + Right Spots + Pars', '1. "Spots L" और "Spots R" सेव करें।\n2. "Spots L" चुनें, Shift दबाकर "Spots R" चुनें और Add Everything से Pars जोड़ें।\n3. "+" से "All Stage" नाम से नया ग्रुप सेव करें।'}},
		encoders = {title='6. एनकोडर और गुण', summary='डायल व्हील, 4 गुण पेज, Locate, Follow और बैकग्राउंड क्लिक सुरक्षा।', secs={
			{'श्रेणियाँ व व्हील', 'Intensity (dim, strobe, RGB), Optic (iris, gobo, spin, zoom), Position (pan, tilt, height) और Dynamic। Locate 100% सफेद करता है और खुले एनकोडर के पीछे क्लिक ब्लॉक रहते हैं।'},
		}, example={'उदाहरण: बीम पोजीशन सेव करना', '1. ग्रुप चुनें -> Encoders -> Locate दबाएँ।\n2. Tilt नीचे और Zoom कम करके Position में "+" से 1.2s फ़ेड के साथ सेव करें।'}},
		tricks = {title='7. ट्रिक्स टैब (फेज़ व सममिति)', summary='बिना प्रीसेट बिगाड़े Highlight, Groups, Blocks, Wings, Align और Shuffle।', secs={
			{'Groups, Blocks, Wings और Align', 'Groups पैटर्न दोहराता है, Blocks पड़ोसियों को जोड़ता है, Wings दायाँ-बायाँ मिरर करता है (-Wings तरंग उलटता है) और Align पैन/टिल्ट फैन बनाता है।'},
		}, example={'उदाहरण: क्रॉस एक्स पैन फैन', '1. 8 Wash चुनें -> Encoders -> Tricks -> Wings = 2, Align = <>।\n2. Pan +25 करने पर बाएँ व दाएँ हिस्से बराबर अंदर मुड़ेंगे।'}},
		color_spectrum = {title='8. कलर पूल (8 स्लॉट) और स्पेक्ट्रम', summary='1..8 रंगों का पाई डिज़ाइनर, 5 वितरण मोड और लाइव स्पेक्ट्रम व्हील।', secs={
			{'8-स्लॉट पाई डिज़ाइनर', 'स्लॉट 1..8 पर क्लिक करके रंग चुनें (दाएँ क्लिक से साफ़ करें)। क्रम हमेशा छोटे से बड़े स्लॉट का रहता है। मोड: align, pair, odd, even, blocks।'},
		}, example={'उदाहरण: तीन रंगों का ब्लॉक पैटर्न', '1. Color "+" में स्लॉट 1 सियान, 3 सफेद, 7 मैजेंटा चुनें।\n2. नीचे "blocks" चुनें और सेव करें।'}},
		effects = {title='9. इफ़ेक्ट, वेवफॉर्म और प्रीसेट', summary='16 वेवफॉर्म, ग्रुप-आधारित प्रभाव, BPM लिंक, Phase और ट्रिगर मोड।', secs={
			{'वेवफॉर्म व स्केल', 'केवल चुने हुए ग्रुप पर चलता है। 16 वेवफॉर्म (sine, pwm, bump, ramp+, random, swing आदि) के साथ Width, Phase (0..360) और Scale (Absolute/Relative) चुनें।'},
		}, example={'उदाहरण: सेंटर-आउट डिमर वेव', '1. ग्रुप चुनें -> Effects "+" -> Custom Effect।\n2. Dim, Sine, Width 40, Phase 0..360, Wings 2, BPM 128, Relative सेट करें।'}},
		steps = {title='10. स्टेप्स (ADSR मैक्रो)', summary='Wait, Attack, Dwell, Decay और स्वच्छ Revert के साथ वन-शॉट क्यू।', secs={
			{'Step बनाम Effect', 'Effect लगातार चलता है जबकि Step निर्धारित समय में एक बार चमककर Revert से वापस बेस लुक लाता है।'},
		}, example={'उदाहरण: ब्लाइंडर पंच हिट', '1. Blinders -> Steps "+" -> dim (0 -> 100), Attack 0.04s, Dwell 0.2s, Decay 0.55s, Revert ON, Single Shot ON -> Spacebar पर बाइंड करें।'}},
		gobos = {title='11. गोबो, डिकल, ज़ूम व आइरिस', summary='रिंग पैटर्न, डिकल, 2D ड्रॉ पैड, Zoom बनाम Iris और रेकास्ट।', secs={
			{'ज़ूम बनाम आइरिस', 'Zoom पूरे बीम का फैलाव बदलता है और Iris प्रत्येक गोबो बिंदु का आकार (5..100%)। About में Individual Raycast डिफ़ॉल्ट बंद रहता है।'},
		}, example={'उदाहरण: घूमती हुई स्टार टनल', '1. Profile चुनकर Octo गोबो या "+" से स्टार बनाएँ।\n2. Optic में Gobo Spin = 35, Zoom = 80 और Iris = 25% करें।'}},
		textures = {title='12. बीम टेक्सचर और कस्टम बीम', summary='Wrap, Stretch व Static बीम पैटर्न और नया बीम क्रिएटर।', secs={
			{'कस्टम बीम', '"+" -> Create Custom Beam में Name*, Texture ID*, Mode, Speed, Brightness व Glow सेट कर सकते हैं।'},
		}, example={'उदाहरण: तेज़ नियॉन स्ट्रीक बीम', '1. Texture "+" -> अपनी स्ट्राइप ID डालें, Mode = Wrap, Speed = 3, Emission = 1 रखें और लेज़र/प्रोफ़ाइल पर लागू करें।'}},
		lasers = {title='13. लेज़र (150 प्रीसेट व फ़्रेम)', summary='12 श्रेणियों में 150 प्रीसेट, फ़्रेम-बाय-फ़्रेम एडिटर और स्मूथ इंटरपोलेशन।', secs={
			{'150 प्रीसेट व फ़्रेम एडिटर', 'लेज़र चुनकर Effects "+" खोलें: Presets और Frame by Frame दोनों मिलेंगे। 15-बीम डेटा 12-बीम पर बिना रुके चलता है और बीच के फ़्रेम खुद बन जाते हैं।'},
		}, example={'उदाहरण: 18 FPS कस्टम लेज़र स्वीप', '1. लेज़र चुनें -> Frame by Frame -> Frame 1 व Frame 2 सेट करें।\n2. Auto-Interpolate दबाएँ, FPS = 18 व Loop ON करें।'}},
		gifs = {title='14. LED डिस्प्ले और GIF बनाना', summary='स्प्राइटशीट (FPR, Frames, Rows) से कस्टम GIF बनाना और अलग-अलग स्क्रीन ग्रुप चलाना।', secs={
			{'स्प्राइटशीट नियम', 'Roblox पर अपलोड ग्रिड इमेज की ID*, Name*, FPS, FPR (कॉलम), Total Frames व Rows डालें। कटिंग के लिए Width/Height (px) भी दे सकते हैं।'},
			{'डिस्प्ले ग्रुप लक्ष्य', 'GIF स्लॉट पर राइट-क्लिक -> Display Target Group से अलग-अलग स्क्रीन पर अलग GIF एक साथ चलाएँ।'},
		}, example={'उदाहरण: 4x4 ग्रिड GIF चलाना', '1. 4x4 (16 फ़्रेम) स्प्राइटशीट अपलोड करें।\n2. GIF "+" -> "+" में FPR = 4, Frames = 16, FPS = 20 भरें और Display Group चुनकर चलाएँ।'}},
		hoists = {title='15. होइस्ट और ट्रस झुकाव भौतिकी', summary='दो मोटरों से वास्तविक ट्रस टिल्ट, ऊँचाई सीमा और पोजिशन स्वीप।', secs={
			{'ट्रस टिल्ट भौतिकी', 'एक तरफ़ का होइस्ट नीचे करने पर जुड़ा हुआ ट्रस बिना टूटे असली चेन-होइस्ट की तरह झुकता है।'},
		}, example={'उदाहरण: तिरछा सेंटर ट्रस', '1. Hoist #1 को Height = -10 और #2 को 0 पर रखकर Position में 2.5s फ़ेड के साथ सेव करें।'}},
		pyro = {title='16. पायरोटेक्निक और आतिशबाज़ी', summary='कोल्ड स्पार्क, फ्लेम, CO2, कन्फेटी और कस्टम ड्रॉ रॉकेट शेल।', secs={
			{'मोड्स व कस्टम शेल', 'ON/OFF, HOLD, PULSE व RAND मोड में ऊँचाई व रंग बदलें। आतिशबाज़ी में 2D पैड पर दिल/तारे बनाकर Crackle चालू करें।'},
		}, example={'उदाहरण: Hold बटन से CO2 और कस्टम हार्ट शेल', '1. CO2 को HOLD मोड के साथ "G" कुंजी पर सेट करें।\n2. Firework "+" में Heart स्टैम्प चुनें, Crackle ON करें और Test Launch दबाएँ।'}},
		faders = {title='17. फेडर्स, प्लेबैक और शो फ़ाइल', summary='.../विंडो/स्लॉट रिएक्टिव लिंक, ARM->REC टाइमकोड, की-बाइंड, घड़ी और 11 भाषाएँ।', secs={
			{'लाइव लिंक, रिकॉर्ड व सेव', 'Search से इफ़ेक्ट BPM को फेडर से जोड़ें। Clock स्लाइडर छोड़ने पर समय बदलता है। Record (ARM->REC) Timecode रिकॉर्ड करता है। Show File में 10 वर्ज़न और Oops में 15 Undo मिलते हैं।'},
		}, example={'उदाहरण: फेडर से स्टेज BPM बदलना', '1. "Tempo" फेडर (60..180) बनाएँ।\n2. Effect -> BPM -> Search से "Tempo" जोड़ें और लाइव शो में गति स्लाइड करें।'}},
		migration = {title='18. फ्लक्स इम्पोर्टर व GPL-3.0', summary='About से एक क्लिक में पुराना Legacy Kit डेटा लाना और ओपन-सोर्स GPL-3.0 हैंडओवर।', secs={
			{'ऑन-डिमांड माइग्रेशन', 'केवल "Import Legacy Kit" दबाने पर Blur हर फिक्सचर के लिए 3 पेज (Main, FX, Color) बनाता है। GPL-3.0 के तहत पूर्णतः निःशुल्क।'},
		}, example={'उदाहरण: पुराना फ्लक्स शो अपग्रेड', '1. Workspace में Legacy Kit और Blur साथ रखें, Play दबाएँ और About -> Import Legacy Kit क्लिक करें।\n2. शो सेव करके पुराना फ्लक्स हटा दें।'}},
	},
	zh = {
		overview = {title='1. 概览与设置', summary='Blur v1 完整架构、Config.Settings、白名单、StreamingEnabled 与场景快照。', secs={
			{'目录架构与组件', '- Workspace.Blur.Core: 调色盘、主题、灯具规格、烟火/激光预设、多语言与启动引导。\n- Config.Settings: 演出名、自动保存、白名单权限、光束与默认语言。\n- Stages.Main.Rig: 舞台灯具 (main)、葫芦 (hoist)、烟火 (pyro)、礼花 (fireworks)。'},
			{'流式持久化与场景快照', '开启 StreamingEnabled 时直接在 Rig 模型上启用 Persistent 持久化；ServerHost 开机将静态舞台缓存在 ReplicatedStorage.BlurMapSnapshot 供 3D 布局编辑器使用。'},
		}, example={'实战示例: 新舞台首次安全配置', '1. 打开 Stages.Main.Config.Settings。\n2. 将 public 设为 false，在 whitelist 填入你的 UserId，开启 autosave。\n3. 启动 Play，进入控制台，在 Extras -> 演出文件 保存初始档案。'}},
		rig = {title='2. 灯架与自动识别', summary='1..N 编号规则、use 文件夹结构识别以及 Reducer 光源合批。', secs={
			{'自动识别规则', '将编号 1, 2, 3... 的模型放入 Rig.main / hoist / pyro:\n- use/lamps/beam 或 gobo -> 图案摇头灯 (Profile)\n- use/lamp + pan/tilt -> 染色摇头灯 (无电机则为静态帕灯)\n- use/pixels 含 Beams -> 激光; 含 Lights -> 像素矩阵\n- use/screen 或 display -> LED 视频屏 (GIF)。'},
			{'Reducer 性能优化', 'Reducer 自动合并密集像素灯源以大幅降低大型舞台渲染开销。'},
		}, example={'实战示例: 免代码接入 8 台定制光束灯', '1. 在 Rig.main 下新建 MySpot 文件夹，按从左到右命名为 "1" 到 "8"。\n2. 确保内含 use/lamps/beam 与 Pan/Tilt 关节。\n3. 运行游戏，打开选择灯具即可直接选中。'}},
		canvas = {title='3. 画布、标签与页面', summary='16x8 自由网格排版、5 子页面、Extend/Duplicate 屏幕模式与主题渐变。', secs={
			{'16x8 网格与窗口管理', '在空白网格右键拖拽即可创建任意功能窗口；右键窗口左上角标题格可重命名、变色、移动缩放或删除。'},
			{'多页面、多屏与主题', '每个标签支持 5 个页面；在 Viewport 切换扩展 (Extend)、复制、主副屏模式；在 其他 -> 主题 设置 GIF 壁纸与渐变。'},
		}, example={'实战示例: 双屏控制台分工排版', '1. Console_1 第 1 页放置编组与总控推子。\n2. 第 2 页放置效果与颜色，Viewport 选 Extend 让 Console_2 独立显示第 2 页。'}},
		select = {title='4. 选择灯具与 3D 布局编辑器', summary='使用选择向导、在 3D 视图涂抹序号路径以及混合多型号灯具。', secs={
			{'3D 布局编辑器操作', '1. 顶部栏点 选择灯具 -> 选型号与模块 -> 打开编辑器。\n2. 右键拖曳旋转视角，WASD + Q/E 飞行查看 BlurMapSnapshot。\n3. 点击/拖过灰色圆点按 1, 2, 3... 顺序涂白 (代表效果行进顺序)。'},
			{'叠加多种不同灯具', '当已有选中灯具时，选择向导会自动解锁 "全选加入" 与 "编辑器加入"，方便把光束、染色和帕灯混编在同一选中中。'},
		}, example={'实战示例: 桁架中心向外扩散顺序', '1. 对 8 台 Profile 打开 3D 布局编辑器。\n2. 先点最中间 #4 与 #5 (序号 1、2)，再往两端 #1 与 #8 依次点击。\n3. 确认后套用 0..360 相位波浪，光波会从中心向两侧爆发。'}},
		groups = {title='5. 保存与合并编组', summary='保存常用编组、使用 Shift/Ctrl 叠加合并多个编组以及对比覆盖编辑。', secs={
			{'新建与覆盖编辑', '选中灯具后在编组池点 "+" 勾选确认即可保存；右键已有编组 -> 编辑可左右对比新旧选择。'},
			{'合并多个编组', '- 左键单击编组会替换当前选择。\n- 按住 Shift (或 Ctrl) 再左键其他编组即可叠加合并!\n- 合并好后点击空白 "+" 槽位即可保存为新的总编组。'},
		}, example={'实战示例: 合并左/右光束 + 面光帕灯', '1. 分别存好 "左光束" 和 "右光束"。\n2. 单击 "左光束"，按住 Shift 点击 "右光束"，再用 选择灯具 添加帕灯。\n3. 点 "+" 存为 "主舞台联动"，之后做效果只会驱动这一组。'}},
		encoders = {title='6. 编码器与属性拨轮', summary='4 大属性页拨轮、Locate 归位、追踪 (Follow) 与底层点击拦截。', secs={
			{'属性分类与防误触', '包含 Intensity(调光/频闪/RGB)、Optic(光圈/图案/旋转/缩放)、Position(水平/垂直/高度) 与 Dynamic(速度)。打开编码器会自动拦截穿透点击。'},
		}, example={'实战示例: 快速定点并保存舞台位置', '1. 选中编组 -> 编码器 -> Locate 高亮。\n2. 调好 Tilt 与缩放后，在 Position 窗口点 "+" 保存 (渐变 1.2 秒)。'}},
		tricks = {title='7. 技巧栏 (相位与对称)', summary='无损调整编组对称性: Highlight、Groups、Blocks、Wings、Align 与 Shuffle。', secs={
			{'对称与分组算法', 'Groups 隔 N 重复; Blocks 每 N 台同步成块; Wings 对称镜像分组 (负值反转波形); Align (<, >, ><, <>, -><, -<>) 无损扇形展开; Highlight 白色隔离预览。'},
		}, example={'实战示例: 水平对称交叉扇形', '1. 选 8 台染色灯 -> 编码器 -> 技巧 -> 设为 Wings = 2, Align = <>。\n2. 切回属性推 Pan +25，左右两侧向中心对称交叉摆动。'}},
		color_spectrum = {title='8. 8 槽色盘与实时光谱', summary='1..8 多槽位饼图调色盘、5 种颜色分布模式及 HSV 光谱转盘。', secs={
			{'8 槽颜色设计器 (+ 与编辑)', '点击 1..8 槽位配色 (右键清除)，自动按编号升序组成无边界渐变饼图。分布模式支持: align(渐变)、pair(成对)、odd(奇)、even(偶)、blocks(分段)。'},
		}, example={'实战示例: 制作三色分段视觉', '1. Color "+" 在 1 号放青色、3 号白色、7 号洋红。\n2. 底部选 "blocks" 确认，应用到 LED 灯条即成三段切色。'}},
		effects = {title='9. 效果池、波形与预设', summary='面向选中编组的 16 种波形、BPM 联动、缩放比例、触发模式及预设库。', secs={
			{'16 种波形与多层叠加', '仅作用于当前编组。支持 sine, cosine, wavy, pwm, bump, ramp+, ramp-, phase 1..3, swing, random；可调宽度、方向、Bounce、0..360 相位与相对/绝对缩放。'},
		}, example={'实战示例: 中心对称脉冲呼吸波', '1. 选中光束组 -> 效果 "+" -> 自定义。\n2. Dim + Sine + Width 40 + Phase 0..360 + Wings 2 + BPM 128 + Relative。'}},
		steps = {title='10. 步序池 (ADSR 定时宏)', summary='带等待延迟、Attack/Dwell/Decay 包络且结束后干净还原的步序引擎。', secs={
			{'Step 与 Effect 区别', 'Effect 连续循环；Step 执行单次或顺序动作并按 ADSR 包络自动还原，最适合打击闪烁、强光脉冲与节奏黑场。'},
		}, example={'实战示例: 节奏强光瞬间闪烁', '1. 选中 Blinders -> 步序 "+" -> dim (0 -> 100)。\n2. Attack 0.04s, Dwell 0.2s, Decay 0.55s, Revert 开, 单次开 -> 绑定空格键。'}},
		gobos = {title='11. 图案、贴图、变焦与光圈', summary='几何光束环、上传贴图/2D 手绘图案、Zoom vs Iris 及独立射线开关。', secs={
			{'Zoom 与 Iris 及射线开关', 'Zoom 扩张整束锥角，Iris 控制内部子光斑大小 (5..100%)。About 内的 独立射线默认关闭以保证百台灯具满帧。'},
		}, example={'实战示例: 旋转锐利空中光隧道', '1. 选 Profile 套用 Octo 图案 (或 "+" 手绘五角星)。\n2. Optic 中调 Gobo Spin = 35, Zoom = 80, Iris = 25%。'}},
		textures = {title='12. 光束纹理与自定义光束', summary='为摇头灯与激光添加 Wrap / Stretch / Static 动态流光纹理。', secs={
			{'定制流光纹理', 'Texture "+" -> Create Custom Beam 输入纹理 ID*、滚动模式、速度、亮度、宽度与发光率即可生成专属光束预设。'},
		}, example={'实战示例: 高速霓虹条纹光束', '1. 新建自定义光束填入竖条纹理 ID。\n2. 设 Wrap, Speed = 3.0, Emission = 1, Brightness = 6 并一键应用。'}},
		lasers = {title='13. 激光 (150 预设与逐帧)', summary='12 大类 150 个预设、智能补帧逐帧编辑器及单机光束单独开关。', secs={
			{'预设库与逐帧补帧', '选中激光后点效果 "+" 可选 150 预设或逐帧编辑器；自动将 15 束数据流畅映射到 12 束灯体并在关键帧间生成过渡帧。'},
		}, example={'实战示例: 18 FPS 平滑扇面扫描', '1. 选中激光组 -> 效果 "+" -> Frame by Frame。\n2. 摆好第 1 帧低角度与第 2 帧高角度，点自动插值并设为 18 FPS 循环。'}},
		gifs = {title='14. LED 显示屏与创建 GIF', summary='切分 Roblox 精灵图 (FPR/帧数/行数/像素尺寸) 并绑定不同大屏编组播放。', secs={
			{'精灵图切分规则', '填入名称*、精灵图 Asset ID*、FPS、FPR(每行帧数)、总帧数与行数(或自动)；若有留白边距可填入精确宽高像素。'},
			{'并发多屏编组', '右键 GIF 槽位 -> 选择目标显示编组，不同大屏组可同时独立播放不同动画。'},
		}, example={'实战示例: 制作 4x4 动态舞台背景', '1. 上传 4x4 (共 16 帧) 精灵图到 Roblox。\n2. GIF "+" -> "+" 填 FPR = 4, Frames = 16, FPS = 20。\n3. 右键绑定 "主屏" 编组并点击播放。'}},
		hoists = {title='15. 葫芦与物理倾斜桁架', summary='双葫芦独立升降自动带动桁架物理倾斜、限位保护与波动效果。', secs={
			{'双电机倾斜物理', '降下左侧葫芦同时保持右侧不动，连接的桁架会像真实舞台电动葫芦一样自然倾斜，灯具焊点保持稳固。'},
		}, example={'实战示例: 舞台中区斜挂桁架', '1. 选 1 号左葫芦把 Height 设为 -10，2 号保持 0。\n2. 存为 2.5 秒渐变的倾斜位置槽位。'}},
		pyro = {title='16. 烟火特效与礼花弹', summary='冷焰火、喷火柱、CO2 气柱、彩带及手绘 2D 礼花弹的 4 种触发方式。', secs={
			{'触发模式与礼花参数', '支持 ON/OFF 开关、HOLD 按住喷发、PULSE 定时喷发、RAND 随机波纹。礼花支持高度、星点数量、重力、彩环与爆裂声。'},
		}, example={'实战示例: CO2 按住喷射 + 心形礼花', '1. 选中 CO2 設 HOLD 模式绑定 "G" 键。\n2. 礼花 "+" -> 手绘面板选心形并开启 Crackle -> 测试发射！'}},
		faders = {title='17. 推子、回放与演出管理', summary='.../窗口/槽位实时绑定、Playback 队列、ARM->REC 录制、时钟与 11 国语言。', secs={
			{'联动路径、时间码与撤回', '用 Search 把 BPM/延迟绑到推子 (如 .../Speed/Dim)。Playback 顺序走台，Clock 松手即时改天色，Record 录制进时间码，支持 10 次历史快照、15 步 Oops 撤回与 per-user 多语言。'},
		}, example={'实战示例: 用总推子实时控舞台节奏', '1. 建一个 60..180 的 "Tempo" 推子。\n2. 在效果 BPM 点放大镜选中该推子，推拉即可平滑变速。'}},
		migration = {title='18. Legacy Kit 一键导入与 GPL-3.0', summary='按需扫描导入 Legacy Kit 工程为 3 页标签页与开源交付说明。', secs={
			{'零耦合 Legacy Kit 导入', '点击 关于 -> 导入 Legacy Kit 后自动生成每个灯具 3 页(主控/FX/颜色)及快捷键，再迁移模型到 Rig 并删除旧套件即可。全部代码按 GPL-3.0 开源。'},
		}, example={'实战示例: 无损升级 Legacy Kit 工程', '1. 将旧版 Legacy Kit 与 Blur 同放于 Workspace 并运行 Play。\n2. 打开 关于 -> 导入 Legacy Kit。\n3. 保存 Blur 档案并在编辑模式移除旧 Legacy Kit 模型。'}},
	},
	de = {
		overview = {title='1. Übersicht & Setup', summary='Blur v1 Struktur, Config.Settings, Whitelist, StreamingEnabled und Map-Snapshot.', secs={
			{'Ordneraufbau & Module', '- Workspace.Blur.Core: Palette, Thema, Specs, Pyro/Laser-Kataloge, Locale & Bootstrap.\n- Stages.Main.Config.Settings: Whitelist, Show-Name, Autosave, Beams & Standardsprache.\n- Client BlurPools: Erzeugt Boden-Gobo-Projektionen lokal auf dem Client.'},
			{'Streaming & Map-Snapshot', 'Bootstrap setzt ModelStreamingMode = Persistent direkt auf Rig-Modelle. ServerHost erstellt ReplicatedStorage.BlurMapSnapshot für den 3D-Layout-Editor.'},
		}, example={'Praxisbeispiel: Erstes Bühnen-Setup', '1. Öffne Config.Settings in Studio.\n2. Setze public = false, trage deine UserId ein und aktiviere autosave.\n3. Im Play-Modus per Extras -> Showfile speichern.'}},
		rig = {title='2. Rig & Auto-Erkennung', summary='Nummerierte Modelle 1..N, use-Ordnerstruktur und Reducer-Optimierung.', secs={
			{'Auto-Erkennung über use', 'Lege Modelle 1, 2, 3... in Rig.main / hoist / pyro:\n- use/lamps/beam oder gobo -> Profile / Spot\n- use/lamp + Pan/Tilt -> Wash (sonst Par)\n- use/pixels mit Beams -> Laser (mit Lights -> Matrix)\n- use/screen oder display -> LED GIF-Display.'},
		}, example={'Praxisbeispiel: 8 neue Spots hinzufügen', '1. Erstelle Rig.main.MySpot mit Modellen "1" bis "8".\n2. Füge use/lamps/beam und Pan/Tilt-Gelenke ein.\n3. MySpot erscheint automatisch im Auswahl-Dialog.'}},
		canvas = {title='3. Canvas, Tabs & Seiten', summary='Freies 16x8-Raster mit 5 Seiten pro Tab, Extend/Duplicate und Themes.', secs={
			{'16x8-Raster & Fenster', 'Rechtsklick + Ziehen zeichnet Fenster. Rechtsklick auf den Titel öffnet Eigenschaften (Umbenennen, Verschieben, Duplizieren, Löschen).'},
			{'Seiten, Viewports & Themes', 'Bis zu 5 Seiten pro Tab. Viewport wechselt zwischen Extend, Duplicate, Primary, Secondary; Themes steuert GIF-Hintergründe & Farbverläufe.'},
		}, example={'Praxisbeispiel: 2-Monitor-Konsole', '1. Lege Gruppen und Master auf Seite 1 von Console_1.\n2. Nutze Viewport -> Extend, um Effekte auf Console_2 Seite 2 getrennt anzuzeigen.'}},
		select = {title='4. Auswahl & 3D-Layout-Editor', summary='Geräte wählen, Reihenfolge im 3D-Modell malen und Typen mischen.', secs={
			{'3D-Layout-Editor', '1. Wähle Select Fixtures -> Typ & Modul -> Launch Editor.\n2. Rechtsklick dreht die Kamera, WASD + Q/E fliegt über BlurMapSnapshot.\n3. Klicke/ziehe über graue Punkte (1, 2, 3... weiß gefärbt).'},
			{'Mehrere Typen mischen', 'Sobald Geräte gewählt sind, erscheinen "Alles hinzufügen" und "Per Editor hinzufügen", um z.B. Profiles + Washes zu kombinieren.'},
		}, example={'Praxisbeispiel: Center-Out-Reihenfolge malen', '1. Öffne Launch Editor für deine Truss-Spots.\n2. Wähle zuerst #4 und #5 in der Mitte, danach #1 und #8 außen.\n3. Effekte mit Phase 0..360 laufen nun exakt von innen nach außen.'}},
		groups = {title='5. Gruppen erstellen & kombinieren', summary='Auswahlen speichern, mit Shift/Ctrl Gruppen zusammenführen und bearbeiten.', secs={
			{'Speichern & Kombinieren', '- Normalklick auf eine Gruppe ersetzt die Auswahl.\n- Halte Shift oder Ctrl gedrückt und klicke weitere Gruppen, um sie ZUSAMMENZUFÜGEN.\n- Speichere die kombinierte Auswahl per "+" als neue Master-Gruppe.'},
		}, example={'Praxisbeispiel: Spots Links + Rechts + Pars mischen', '1. Speichere "Spots L" und "Spots R".\n2. Klicke "Spots L", halte Shift und klicke "Spots R", plus Pars per Select.\n3. Klicke "+" bei Gruppen -> "Gesamtfront".'}},
		encoders = {title='6. Encoder & Attribute', summary='Drehräder, 4 Attribut-Seiten, Locate, Follow und Klick-Blockierung.', secs={
			{'Kategorien & Sicherheit', 'Intensity, Optic (Zoom, Iris, Gobo, Spin), Position und Dynamic. Locate setzt auf 100% Weiß. Offene Encoder blockieren Klicks auf dahinterliegende Pools.'},
		}, example={'Praxisbeispiel: Position einfangen', '1. Gruppe wählen -> Encoders -> Locate.\n2. Tilt und Zoom einstellen, dann in Positions "+" mit 1.2s Fade speichern.'}},
		tricks = {title='7. Tricks-Tab (Phase & Symmetrie)', summary='Nicht-destruktive Fächer mit Highlight, Groups, Blocks, Wings, Align und Shuffle.', secs={
			{'Groups, Blocks, Wings & Align', 'Groups wiederholt je N Geräte, Blocks synchronisiert Nachbarn, Wings spiegelt (-N invertiert Welle), Align fächert Encoder-Werte.'},
		}, example={'Praxisbeispiel: Symmetrischer X-Fächer', '1. 8 Washes wählen -> Tricks -> Wings = 2, Align = <>.\n2. Auf Attribute -> Pan +25 drehen: beide Seiten fächern spiegelverkehrt zur Mitte.'}},
		color_spectrum = {title='8. Farbpool (8 Slots) & Spektrum', summary='Einheitlicher 8-Slot-Farbdesigner, 5 Verteilungsmodi und HSV-Spektrumrad.', secs={
			{'8-Slot-Kreisdesigner', 'Klicke beliebige Slots 1..8 (Rechtsklick leert einen Slot). Slots werden aufsteigend sortiert. Modi: align, pair, odd, even, blocks.'},
		}, example={'Praxisbeispiel: Dreifarbiges Block-Layout', '1. Im Farbpool "+" Cyan (1), Weiß (3) und Magenta (7) setzen.\n2. Unten "blocks" wählen und auf LED-Bars anwenden.'}},
		effects = {title='9. Effekte, Wellenformen & Presets', summary='16 Wellenformen auf Gruppenbasis, BPM-Verknüpfung, Scale und Trigger.', secs={
			{'16 Wellenformen & Layer', 'Wirkt strikt auf die aktive Gruppe. 16 Formen (sine, pwm, bump, ramp+, random usw.) mit Width, Phase 0..360, Relative/Absolute und BPM-Fader-Links.'},
		}, example={'Praxisbeispiel: Center-Out-Dimmer-Welle', '1. Profil-Gruppe wählen -> Effekte "+" -> Custom.\n2. dim, sine, Width 40, Phase 0..360, Wings 2, BPM 128, Relative.'}},
		steps = {title='10. Steps (ADSR-Makros)', summary='Zeitgesteuerte Einmal-Sequenzen mit Wait, Attack, Dwell, Decay und Revert.', secs={
			{'Step vs. Effekt', 'Effekte laufen endlos; Steps spielen einmalig Attack -> Dwell -> Decay ab und stellen per Revert den Ausgangswert wieder her.'},
		}, example={'Praxisbeispiel: Blinder-Flash per Leertaste', '1. Blinders wählen -> Steps "+" -> dim (0 -> 100), Attack 0.04s, Dwell 0.2s, Decay 0.55s, Revert AN -> per Rechtsklick auf Space binden.'}},
		gobos = {title='11. Gobos, Decals, Zoom & Iris', summary='Geometrische Ringe, Decals, 2D-Zeichenpad, Zoom vs. Iris und Raycast.', secs={
			{'Zoom vs. Iris & Raycast', 'Zoom steuert den Gesamtkegel; Iris skaliert den Punkt-Radius (5..100%). Einzel-Raycast in About ist für 100+ Geräte standardmäßig aus.'},
		}, example={'Praxisbeispiel: Rotierender Stern-Tunnel', '1. Profiles wählen -> Gobo Octo (oder Stern per "+" zeichnen).\n2. Optic: Spin = 35, Zoom = 80, Iris = 25%.'}},
		textures = {title='12. Strahl-Texturen & Eigene Beams', summary='Wrap/Stretch/Static-Muster für Profiles, Washes & Laser sowie eigener Builder.', secs={
			{'Eigene Strahl-Presets', 'Über "+" -> Create Custom Beam lassen sich Textur-ID*, Modus, Geschwindigkeit, Helligkeit, Breite und Glow frei definieren.'},
		}, example={'Praxisbeispiel: Schneller Plasma-Strahl', '1. Texture "+" -> eigene ID eingeben, Modus Wrap, Speed 3.0, Emission 1.'}},
		lasers = {title='13. Laser (150 Presets & Frames)', summary='150 Presets in 12 Kategorien, Frame-by-Frame mit Interpolation & Einzelstrahlen.', secs={
			{'150 Presets & Frame-by-Frame', 'Mit gewählten Lasern bietet Effekte "+" 150 Presets sowie Frame-by-Frame inkl. automatischer Zwischenbild-Berechnung auf 12/15 Beams.'},
		}, example={'Praxisbeispiel: Weicher Pan/Tilt-Fächer', '1. Laser wählen -> Frame by Frame -> Frame 1 & 2 setzen.\n2. Auto-Interpolate klicken, FPS = 18 & Loop = AN.'}},
		gifs = {title='14. LED-Displays & GIFs erstellen', summary='Spritesheets nach FPR/Frames/Rows schneiden und Display-Gruppen zuweisen.', secs={
			{'Spritesheet-Einstellungen', 'Name*, Image ID*, FPS, FPR (Spalten), Frames und Rows angeben (bei Rändern exakte Pixel-Breite/-Höhe). Per Rechtsklick Display-Zielgruppe wählen.'},
		}, example={'Praxisbeispiel: 4x4 Spritesheet abspielen', '1. 4x4 Sheet (16 Bilder) hochladen.\n2. GIF "+" -> "+" mit FPR = 4, Frames = 16, FPS = 20 anlegen und per Rechtsklick auf "Main Wall" legen.'}},
		hoists = {title='15. Kettenzüge & Neigungsphysik', summary='Asymmetrisches Neigen von Traversen durch 2+ Motoren, Limits & Wellen.', secs={
			{'Realistisches Traversen-Neigen', 'Senkt man den linken Hoist ab, neigt sich die Traverse physikalisch sauber zum tieferen Motor ohne Schweißpunkte zu lösen.'},
		}, example={'Praxisbeispiel: Geneigte Front-Traverse', '1. Hoist #1 auf Höhe -10 stellen, #2 auf 0 lassen und Position mit 2.5s Fade speichern.'}},
		pyro = {title='16. Pyrotechnik & Feuerwerk', summary='Funken, Flammen, CO2, Konfetti und gezeichnete Shells via Toggle/Hold/Pulse/Rand.', secs={
			{'Modi & Custom Shells', 'Pyro-Slots unterstützen ON/OFF, HOLD, PULSE und RAND sowie Höhe & Farbe. Feuerwerke bieten fertige Presets oder 2D-Formen mit Crackle.'},
		}, example={'Praxisbeispiel: CO2-Hold auf Taste G', '1. CO2 wählen -> Pyro "+" -> Geyser, Mode = HOLD, Taste "G".\n2. Feuerwerk "+" -> Herz zeichnen, Crackle AN -> Test Launch.'}},
		faders = {title='17. Fader, Playbacks & Showfiles', summary='Reaktive .../Fenster/Slot-Links, Cues, ARM/REC Timecode, Uhr & 11 Sprachen.', secs={
			{'Links, Recording & Verlaufs-Snapshots', 'Binde Fader live an BPM/Dim. Record (ARM->REC) zeichnet Cues in Timecode auf. 15 Undo-Stufen (Oops), 10 Snapshots & 11 lokale Sprachen.'},
		}, example={'Praxisbeispiel: Live-BPM per Fader steuern', '1. Fader "Tempo" (60..180) anlegen.\n2. Im Effekt unter BPM auf die Lupe klicken und "Tempo" auswählen.'}},
		migration = {title='18. Legacy Kit-Importer & GPL-3.0', summary='Ein-Klick-Migration von Legacy Kit auf 3-Seiten-Tabs und Open-Source-Übergabe.', secs={
			{'On-Demand Importer', 'Nur beim Klick auf "Legacy Kit importieren" in About werden alle Legacy Kit-Geräte, Makros und Hotkeys in 3-Seiten-Tabs gewandelt. Frei unter GNU GPL-3.0.'},
		}, example={'Praxisbeispiel: Alte Legacy Kit-Show übernehmen', '1. Legacy Kit neben Blur im Workspace lassen, Play starten.\n2. About -> Legacy Kit importieren klicken, speichern und altes Kit entfernen.'}},
	},
	pt = {
		overview = {title='1. Visão Geral e Setup', summary='Estrutura do Blur v1, Config.Settings, Whitelist, StreamingEnabled e BlurPools.', secs={
			{'Arquitetura e Pastas', '- Workspace.Blur.Core: Paleta, Tema, Specs, Pyro/Laser e Bootstrap.\n- Stages.Main.Config.Settings: Whitelist, salvamento, idioma e feixes.\n- Stages.Main.Rig: Luzes, talhas, pirotecnia e fogos.'},
			{'Streaming e Snapshot do Mapa', 'Bootstrap define ModelStreamingMode = Persistent direto nos modelos em Rig. ServerHost gera ReplicatedStorage.BlurMapSnapshot no início.'},
		}, example={'Exemplo Prático: Primeiro Setup', '1. Abra Config.Settings no Studio.\n2. Defina public = false, adicione seu UserId e ative autosave.\n3. No modo Play, salve em Extras -> Arquivo do Show.'}},
		rig = {title='2. Rig e Autodetecção', summary='Numeração 1..N, anatomia da pasta use e otimizador Reducer.', secs={
			{'Autodetecção por Pasta use', 'Adicione pastas numeradas 1, 2, 3... em Rig.main/hoist/pyro: use/lamps/beam (Profile), use/lamp (Wash/Par), use/pixels (Laser/LED), use/screen (Display GIF). Reducer agrupa pixels para evitar lag.'},
		}, example={'Exemplo Prático: Adicionar 8 Spots', '1. Crie Rig.main.MySpot com modelos "1" a "8".\n2. Inclua use/lamps/beam e juntas Pan/Tilt.\n3. MySpot aparece automaticamente ao selecionar luminárias.'}},
		canvas = {title='3. Tela, Abas e Páginas', summary='Grade 16x8, 5 páginas por aba, Extend/Duplicate e Temas.', secs={
			{'Grade 16x8 e Viewports', 'Clique direito e arraste para criar janelas. Cada aba tem até 5 páginas. Extras -> Tela alterna Extend, Duplicate, Primary e Secondary; Outros -> Temas muda fundos GIF e gradientes.'},
		}, example={'Exemplo Prático: Console em 2 Telas', '1. Crie Grupos e Playback na Página 1 de Console_1.\n2. Coloque Efeitos/Cores na Página 2 e selecione Extend para Console_2 exibir a Página 2.'}},
		select = {title='4. Seleção e Editor 3D', summary='Selecionar luminárias, pintar ordem no Editor 3D e misturar modelos.', secs={
			{'Editor de Layout 3D', '1. Selecione o modelo -> Abrir Editor.\n2. Clique direito gira a câmera, WASD + Q/E voa sobre BlurMapSnapshot e clique nos círculos cinzas para pintar de branco na ordem (1..N).'},
			{'Misturar Vários Modelos', 'Com algo selecionado, o menu libera "adicionar tudo" e "adicionar via editor" para combinar Profiles + Washes + Pars.'},
		}, example={'Exemplo Prático: Varredura do Centro para Fora', '1. Abra Launch Editor para seus 8 Profiles.\n2. Pinte #4 e #5 primeiro (1, 2), depois #1 e #8.\n3. Efeitos com Fase 0..360 irradiam do centro.'}},
		groups = {title='5. Criar e Combinar Grupos', summary='Salvar seleções, unir vários Grupos com Shift/Ctrl e editar lado a lado.', secs={
			{'Salvar e Combinar Grupos', '- Clique normal substitui a seleção.\n- Segure Shift (ou Ctrl) e clique em outros Grupos para SOMAR à seleção ativa!\n- Clique "+" em outro slot de Grupo para salvar o conjunto combinado.'},
		}, example={'Exemplo Prático: Combinar Spots Esq/Dir + Pars', '1. Salve "Spots L" e "Spots R".\n2. Clique em "Spots L", segure Shift e clique em "Spots R", depois adicione Pars.\n3. Salve em "+" como "Frente Completa".'}},
		encoders = {title='6. Encoders e Atributos', summary='Rodas de ajuste, 4 páginas de atributos, Locate, Follow e bloqueio.', secs={
			{'Categorias e Segurança', 'Intensity, Optic (Zoom, Íris, Gobo, Giro), Position e Dynamic. Locate acende 100% branco. Cliques atrás do Encoder ficam bloqueados.'},
		}, example={'Exemplo Prático: Mirar Público e Salvar Posição', '1. Selecione Profiles -> Encoders -> Locate.\n2. Ajuste Tilt e Zoom, então clique "+" na janela de Posições com fade 1.2s.'}},
		tricks = {title='7. Truques (Fase e Simetria)', summary='Highlight, Groups, Blocks, Wings, Align e Shuffle sem sobrescrever presets.', secs={
			{'Groups, Blocks, Wings e Align', 'Groups repete a cada N; Blocks une vizinhos; Wings espelha (-N inverte a onda); Align abre leques simétricos; Highlight isola em branco.'},
		}, example={'Exemplo Prático: Leque X Simétrico', '1. Selecione 8 Washes -> Encoders -> Truques -> Wings = 2, Align = <>.\n2. Volte e ajuste Pan +25 para cruzar os lados ao centro.'}},
		color_spectrum = {title='8. Pool de Cor (8 Slots) e Espectro', summary='Designer unificado de 1..8 cores em pizza, 5 modos e roda HSV.', secs={
			{'Designer de 8 Slots', 'Clique nos slots 1..8 (botão direito limpa). Sempre ordena do menor ao maior. Modos: align (gradiente), pair, odd, even, blocks.'},
		}, example={'Exemplo Prático: Divisão Tricolor', '1. Em Cor "+", coloque Ciano em 1, Branco em 3 e Magenta em 7.\n2. Escolha "blocks" embaixo e aplique em barras LED.'}},
		effects = {title='9. Efeitos, Formas e Presets', summary='16 ondas em camadas por grupo, links BPM, Escala e modos de disparo.', secs={
			{'16 Formas de Onda', 'Age apenas no grupo ativo. Formas: sine, cosine, wavy, pwm, bump, ramp+, ramp-, phase 1..3, swing, random com Largura, Direção, Fase e Escala Relativa/Absoluta.'},
		}, example={'Exemplo Prático: Onda de Dimmer do Centro', '1. Selecione Profiles -> Efeitos "+" -> Custom.\n2. Dim, Sine, Width 40, Phase 0..360, Wings 2, BPM 128, Relative.'}},
		steps = {title='10. Steps (Macros Temporizados)', summary='Sequências ADSR de disparo único com Wait, Attack, Dwell, Decay e Revert.', secs={
			{'Step vs Effect', 'Efeitos ficam em loop; Steps rodam Attack -> Dwell -> Decay e restauram a cena base com Revert ativo.'},
		}, example={'Exemplo Prático: Flash de Blinders', '1. Selecione Blinders -> Steps "+" -> dim (0 -> 100), Attack 0.04s, Dwell 0.2s, Decay 0.55s, Revert ON -> atalho na Barra de Espaço.'}},
		gobos = {title='11. Gobos, Decals, Zoom e Íris', summary='Anéis geométricos, decals, desenho livre 2D, Zoom vs Íris e Raycast.', secs={
			{'Óptica e Raycast', 'Zoom abre o cone total; Íris ajusta o tamanho de cada ponto do gobo (5..100%). Raycast Individual em Sobre vem desligado por padrão.'},
		}, example={'Exemplo Prático: Túnel Estelar Giratório', '1. Selecione Profiles -> Gobo Octo (ou desenhe estrela em "+").\n2. Em Óptica: Spin = 35, Zoom = 80, Íris = 25%.'}},
		textures = {title='12. Texturas de Feixe', summary='Padrões Wrap, Stretch e Static em Profiles, Washes e Lasers + criador próprio.', secs={
			{'Criador de Feixe', 'Em Textura "+" -> Create Custom Beam defina Nome*, Image ID*, Modo, Velocidade, Brilho, Largura e Glow.'},
		}, example={'Exemplo Prático: Feixe Plasma Veloz', '1. Crie feixe com ID listrado, Wrap, Velocidade = 3.0, Emission = 1 e aplique em Lasers.'}},
		lasers = {title='13. Lasers (150 Presets e Frames)', summary='150 presets em 12 categorias, editor quadro a quadro com interpolação.', secs={
			{'150 Presets e Quadro a Quadro', 'Com Lasers ativos, Efeitos "+" abre Presets (150) e Quadro a Quadro (mapeia 15 canais em 12 feixes e gera quadros intermediários).'},
		}, example={'Exemplo Prático: Varredura Suave 18 FPS', '1. Lasers selecionados -> Efeitos "+" -> Frame by Frame.\n2. Crie Quadro 1 e 2, clique Auto-Interpolate, FPS = 18 e Loop ON.'}},
		gifs = {title='14. Displays LED e Criação de GIFs', summary='Fatie spritesheets (FPR/Frames/Rows) e toque GIFs simultâneos por Grupo.', secs={
			{'Spritesheet e Grupos', 'Informe Nome*, Image ID*, FPS, FPR (colunas), Total Frames e Rows (ou Auto). Clique direito -> Grupo Alvo de Display para tocar diferentes GIFs juntos.'},
		}, example={'Exemplo Prático: Spritesheet 4x4 no Telão', '1. Suba uma grade 4x4 (16 quadros).\n2. Em GIF "+" -> "+": FPR = 4, Frames = 16, FPS = 20 -> vincule ao grupo "Main Screen".'}},
		hoists = {title='15. Talhas e Física de Inclinação', summary='Inclinação física com 2+ talhas Rig.hoist, limites de queda e ondas.', secs={
			{'Inclinação Real de Truss', 'Abaixando apenas a talha esquerda, o truss inclina naturalmente entre os dois motores sem soltar soldas.'},
		}, example={'Exemplo Prático: Inclinar Truss Frontal', '1. Selecione Hoist #1 com Height = -10 mantendo #2 em 0 e salve Posição com fade 2.5s.'}},
		pyro = {title='16. Pirotecnia e Fogos de Artifício', summary='Faíscas frias, chamas, CO2, confete e fogos desenhados em Hold/Pulse/Rand.', secs={
			{'Modos e Desenho 2D', 'Modos: ON/OFF, HOLD, PULSE e RAND com Altura e Cor. Fogos aceitam presets ou formas desenhadas (Coração/Estrela) com Crackle.'},
		}, example={'Exemplo Prático: CO2 em Hold + Coração Aéreo', '1. CO2 em HOLD na tecla "G".\n2. Fogo "+" -> Desenho -> Coração, Crackle ON, Altitude 95 -> Test Launch.'}},
		faders = {title='17. Faders, Playbacks e Showfiles', summary='Links reativos .../Janela/Slot, Cues, ARM->REC Timecode, Relógio e 11 idiomas.', secs={
			{'Links, Gravação e Histórico', 'Ligue faders ao vivo a BPM/Dim. Relógio aplica ao soltar. Record grava em Timecode; 10 históricos no DataStore, 15 Undos e 11 idiomas individuais.'},
		}, example={'Exemplo Prático: BPM ao Vivo no Fader', '1. Crie Fader "Tempo" (60..180).\n2. No Efeito, clique em BPM -> Lupa -> selecione "Tempo".'}},
		migration = {title='18. Migração Legacy Kit e GPL-3.0', summary='Importação Legacy Kit em abas de 3 páginas e guia open-source GNU GPL-3.0.', secs={
			{'Importador Sob Demanda', 'Ao clicar "Importar Legacy Kit" em Sobre, cria 1 aba por luminária (Principal, FX, Cor) e atalhos. Código aberto GPL-3.0.'},
		}, example={'Exemplo Prático: Migrar Show Legacy Kit', '1. Deixe Legacy Kit e Blur no Workspace e dê Play.\n2. Sobre -> Importar Legacy Kit -> salve o show e remova o kit antigo.'}},
	},
	ro = {
		overview = {title='1. Prezentare și Setări', summary='Structura Blur v1, Config.Settings, Whitelist, Streaming și Snapshot hartă.', secs={
			{'Arhitectură', '- Workspace.Blur.Core: Paletă, teme, cataloage, traduceri.\n- Config.Settings: Whitelist, autosalvare, limbă.\n- Client BlurPools: Proiecții gobo pe podea create local.'},
			{'Streaming și Snapshot', 'Bootstrap setează ModelStreamingMode = Persistent pe Rig; ServerHost salvează ReplicatedStorage.BlurMapSnapshot pentru Editorul 3D.'},
		}, example={'Exemplu Practic: Configurare Inițială', '1. Deschide Config.Settings.\n2. Setează public = false, adaugă UserId și pornește autosave.\n3. În Play salvează din Extras -> Fișier Show.'}},
		rig = {title='2. Rig și Autodetecție', summary='Numerotare 1..N, folderul use și gruparea Reducer.', secs={
			{'Detecție din use', 'Pune modele 1, 2, 3... în Rig.main/hoist/pyro: use/lamps/beam (Profile), use/lamp (Wash/Par), use/pixels (Laser/LED), use/screen (Display). Reducer grupează matricele dense.'},
		}, example={'Exemplu Practic: Adaugă 8 Spoturi', '1. Creează Rig.main.MySpot cu modelele "1".."8".\n2. Include use/lamps/beam și motoare Pan/Tilt.'}},
		canvas = {title='3. Pânză, File și Pagini', summary='Grilă 16x8, 5 pagini per filă, moduri Extend/Duplicate și Teme.', secs={
			{'Grilă și Ecrane', 'Clic dreapta și trage pe grilă pentru ferestre noi. Schimbă Extend/Duplicate din Viewport și fundaluri/gradiente din Altele -> Teme.'},
		}, example={'Exemplu Practic: Consolă pe 2 Ecrane', '1. Pune Grupuri și Playback pe Pagina 1.\n2. Pune Efecte și Culori pe Pagina 2 și activează Extend pe Console_2.'}},
		select = {title='4. Selecție și Editor 3D', summary='Selectare lumini, ordonare în 3D și combinarea mai multor modele.', secs={
			{'Editor Layout 3D', 'Select Fixtures -> model -> Launch Editor. Orbitează cu clic dreapta, zboară cu WASD + Q/E peste BlurMapSnapshot și apasă cercurile gri (devin albe 1..N). Poți adăuga și alte modele cu "adaugă tot".'},
		}, example={'Exemplu Practic: Undă din Centru', '1. În Editorul 3D pictează #4 și #5 primele, apoi spre margini #1 și #8.\n2. Efectele cu Fază 0..360 pornesc din mijloc!'}},
		groups = {title='5. Creare și Combinare Grupuri', summary='Salvează selecții, combină mai multe grupuri cu Shift/Ctrl și editează.', secs={
			{'Combinare Grupuri', 'Clic normal înlocuiește selecția. Ține Shift (sau Ctrl) și apasă alte grupuri pentru a le ADĂUGA împreună, apoi salvează cu "+" într-un Grup Master.'},
		}, example={'Exemplu Practic: Combină Spoturi + Pars', '1. Apasă "Spots L", ține Shift și apasă "Spots R", adaugă Pars.\n2. Salvează cu "+" ca "Scenă Completă".'}},
		encoders = {title='6. Encodere și Atribute', summary='Rotițe, 4 categorii, Locate, Follow și blocare fundal.', secs={
			{'Control Sigur', 'Intensity, Optic (Zoom, Iris, Gobo, Spin), Position și Dynamic. Locate aprinde 100% alb. Panoul blochează clicurile accidentale în spate.'},
		}, example={'Exemplu Practic: Salvare Poziție', '1. Selectează Profiles -> Encoders -> Locate.\n2. Reglează Tilt și Zoom, apoi salvează în Poziții "+".'}},
		tricks = {title='7. Trucuri (Fază și Simetrie)', summary='Highlight, Groups, Blocks, Wings, Align și Shuffle fără suprascriere.', secs={
			{'Algoritmi Trucuri', 'Groups repetă la N, Blocks grupează vecini, Wings oglindește (-N inversează unda), Align distribuie unghiuri simetric.'},
		}, example={'Exemplu Practic: Evantai Pan în X', '1. Alege 8 Washes -> Trucuri -> Wings = 2, Align = <>.\n2. Rotește Pan +25 pentru evantai simetric.'}},
		color_spectrum = {title='8. Culori (8 Sloturi) și Spectru', summary='Selector unic de 1..8 culori tip tort, 5 moduri și roată HSV.', secs={
			{'Designer 8 Sloturi', 'Apasă sloturile 1..8 (clic dreapta șterge). Moduri: align, pair, odd, even, blocks. Roata Spectrum oferă reglaj live.'},
		}, example={'Exemplu Practic: Împărțire în 3 Culori', '1. În Culoare "+", pune Cyan în 1, Alb în 3, Magenta în 7.\n2. Alege "blocks" și aplică pe bare LED.'}},
		effects = {title='9. Efecte, Unde și Presetări', summary='16 forme de undă pe grupuri, legături BPM, Scară și moduri Trigger.', secs={
			{'16 Forme și Parametri', 'Rulează strict pe grupul ales: sine, cosine, wavy, pwm, bump, ramp+, random, swing cu Width, Phase 0..360 și Relative/Absolute.'},
		}, example={'Exemplu Practic: Undă Dimmer', '1. Selectează grupul -> Efecte "+" -> Custom.\n2. dim, sine, Width 40, Phase 0..360, Wings 2, BPM 128.'}},
		steps = {title='10. Pași (Macrouri ADSR)', summary='Secvențe unice cu Wait, Attack, Dwell, Decay și Revert curat.', secs={
			{'Step vs Effect', 'Efectele rulează continuu; Step execută o dată Attack -> Dwell -> Decay și revine curat prin Revert.'},
		}, example={'Exemplu Practic: Flash Blinder pe Spațiu', '1. Blinders -> Pași "+" -> dim (0->100), Attack 0.04s, Dwell 0.2s, Decay 0.55s, Revert ON -> leagă la Space.'}},
		gobos = {title='11. Gobos, Decaluri, Zoom și Iris', summary='Inele geometrice, decaluri, desen 2D, Zoom vs Iris și Raycast.', secs={
			{'Zoom vs Iris și Raycast', 'Zoom deschide conul total; Iris ajustează raza punctului (5..100%). Raycast Individual din Despre este oprit implicit.'},
		}, example={'Exemplu Practic: Tunel Rotativ', '1. Profiles -> Octo Gobo.\n2. Optic: Spin = 35, Zoom = 80, Iris = 25%.'}},
		textures = {title='12. Texturi de Rază', summary='Efecte Wrap, Stretch, Static pe raze + creator propriu.', secs={
			{'Creator Personalizat', 'Apasă "+" -> Create Custom Beam pentru a seta Texture ID*, Mod, Viteză, Lățime și Strălucire.'},
		}, example={'Exemplu Practic: Rază Plasma', '1. Texturi "+" -> Mod Wrap, Viteză = 3.0, Emission = 1.'}},
		lasers = {title='13. Lasere (150 Presetări și Cadre)', summary='150 presetări, editor cadru cu cadru cu interpolare și control unități.', secs={
			{'150 Presetări și Interpolare', 'Cu lasere selectate, Efecte "+" oferă 150 presetări și Cadru cu Cadru cu mapare 12/15 și generare automată de cadre.'},
		}, example={'Exemplu Practic: Evantai 18 FPS', '1. Selectează Lasere -> Frame by Frame -> Cadru 1 și 2 -> Auto-Interpolate la 18 FPS.'}},
		gifs = {title='14. Ecrane LED și Creare GIF', summary='Tăiere spritesheet (FPR/Frames/Rows) și redare pe grupuri de ecrane.', secs={
			{'Parametri Spritesheet', 'Introdu Nume*, Image ID*, FPS, FPR, Frames și Rows (opțional lățime/înălțime în px). Clic dreapta -> Grup Ecran Țintă pentru GIF-uri simultane.'},
		}, example={'Exemplu Practic: Spritesheet 4x4', '1. Încarcă grila 4x4 (16 cadre).\n2. GIF "+" -> "+": FPR = 4, Frames = 16, FPS = 20 -> leagă la grupul "Main Screen".'}},
		hoists = {title='15. Motoare și Înclinare Truss', summary='Înclinare fizică asimetrică cu 2+ motoare Rig.hoist și automatizare.', secs={
			{'Înclinare Reală', 'Coborând motorul stâng, truss-ul se înclină natural spre el fără a pierde sudurile luminilor.'},
		}, example={'Exemplu Practic: Truss Înclinat', '1. Pune Hoist #1 la -10 și #2 la 0 -> salvează Poziția cu fade 2.5s.'}},
		pyro = {title='16. Pirotehnie și Artificii', summary='Scântei reci, flăcări, CO2, confetti și artificii desenate 2D.', secs={
			{'Moduri și Artificii', 'ON/OFF, HOLD, PULSE, RAND + Înălțime și Culoare. Artificiile includ presetări sau desen 2D cu Crackle.'},
		}, example={'Exemplu Practic: CO2 Hold + Inimă', '1. CO2 pe HOLD cu tasta "G".\n2. Artificii "+" -> Desen -> Inimă, Crackle ON -> Test Launch.'}},
		faders = {title='17. Fadere, Playback și Show', summary='Legături .../Fereastră/Slot, Cue-uri, ARM->REC Timecode, Ceas și 11 limbi.', secs={
			{'Control Live și Salvare', 'Leagă BPM de un fader. Ceasul aplică la eliberare. Record înregistrează în Timecode; 10 versiuni salvate, 15 Undo și 11 limbi per utilizator.'},
		}, example={'Exemplu Practic: BPM Live din Fader', '1. Creează fader "Tempo" 60..180.\n2. În Efect apasă BPM -> Lupă -> alege "Tempo".'}},
		migration = {title='18. Import Legacy Kit și GPL-3.0', summary='Import la cerere în 3 pagini per lumină și licență GNU GPL-3.0.', secs={
			{'Import și Licență', 'Butonul din Despre convertește show-ul Legacy Kit în tab-uri cu 3 pagini. Sursă deschisă GPL-3.0.'},
		}, example={'Exemplu Practic: Migrare Legacy Kit', '1. Pune Legacy Kit și Blur împreună, pornește Play.\n2. Despre -> Importă Legacy Kit -> salvează show-ul și șterge kitul vechi.'}},
	},
	tr = {
		overview = {title='1. Genel Bakış ve Kurulum', summary='Blur v1 yapısı, Config.Settings, Whitelist, Streaming ve Harita Anlık Görüntüsü.', secs={
			{'Klasör Yapısı', '- Workspace.Blur.Core: Tema, kataloglar, diller ve Bootstrap.\n- Config.Settings: Whitelist erişimi, oto-kayıt, ışınlar ve dil.\n- Client BlurPools: Zemin gobo projeksiyonları için yerel klasör.'},
			{'Streaming ve Harita Snapshot', 'Bootstrap Rig modellerini doğrudan Persistent yapar; ServerHost 3B düzenleyici için ReplicatedStorage.BlurMapSnapshot oluşturur.'},
		}, example={'Örnek Uygulama: İlk Kurulum', '1. Config.Settings açın.\n2. public = false yapıp UserId ekleyin ve autosave açın.\n3. Play modunda Show Dosyasından kaydedin.'}},
		rig = {title='2. Rig ve Otomatik Algılama', summary='1..N numaralama, use klasör kuralları ve Reducer ışık birleştirme.', secs={
			{'use Klasörü Kuralları', 'Rig.main/hoist/pyro içine 1, 2, 3... numaralı modeller ekleyin: use/lamps/beam (Profile), use/lamp (Wash/Par), use/pixels (Lazer/LED), use/screen (GIF). Reducer yoğun ışıkları birleştirir.'},
		}, example={'Örnek Uygulama: 8 Yeni Spot Ekleme', '1. Rig.main.MySpot klasörüne "1"-"8" modelleri koyun.\n2. use/lamps/beam ve Pan/Tilt eklediğinizde listede otomatik çıkar.'}},
		canvas = {title='3. Tuval, Sekmeler ve Sayfalar', summary='16x8 ızgara pencere çizimi, 5 sayfa, Extend/Duplicate ve Temalar.', secs={
			{'16x8 Izgara ve Görünümler', 'Boş hücrelere sağ tıkla sürükleyerek pencere çizin. Sekme başı 5 sayfa vardır; Viewport ile Extend/Duplicate seçin, Diğer -> Temalar ile arka plan ve gradyan ayarlayın.'},
		}, example={'Örnek Uygulama: Çift Ekran Düzeni', '1. Console_1 Sayfa 1\'e Gruplar ve Playback koyun.\n2. Sayfa 2\'ye Efektler koyup Viewport -> Extend açın.'}},
		select = {title='4. Seçim ve 3B Yerleşim', summary='Armatür seçme, 3B haritada özel sıra boyama ve çoklu tip karıştırma.', secs={
			{'3B Yerleşim Düzenleyici', 'Select Fixtures -> model -> Launch Editor. Sağ tık ile döndürün, WASD+Q/E ile uçun, gri noktaları 1..N beyaza boyayın. Varsa "add everything" ile diğer tipleri de ekleyin.'},
		}, example={'Örnek Uygulama: Merkezden Dışa Dalga', '1. 3B Editörde önce orta #4 ve #5\'i (1, 2) sonra dışları boyayın.\n2. 0..360 fazlı efekt ortadan dışa yayılır.'}},
		groups = {title='5. Grup Oluşturma ve Birleştirme', summary='Seçimleri kaydetme, Shift/Ctrl ile birden fazla grubu birleştirme ve düzenleme.', secs={
			{'Grupları Birleştirme', 'Normal tık seçimi değiştirir. Shift veya Ctrl basılı tutup başka gruplara tıklamak onları EKLEME yapar! Ardından "+" ile ana grup kaydedin.'},
		}, example={'Örnek Uygulama: Sol/Sağ Spot + Par Birleştirme', '1. "Spots L" seçin, Shift basılı tutup "Spots R" tıklayın, Par ekleyin.\n2. "+" ile "Tüm Ön Sahne" olarak kaydedin.'}},
		encoders = {title='6. Enkoderler ve Özellikler', summary='Tekerlekler, 4 özellik sekmesi, Locate, Follow ve arka plan kilidi.', secs={
			{'Özellikler ve Güvenlik', 'Intensity, Optic (Zoom, Iris, Gobo, Spin), Position ve Dynamic. Locate %100 beyaz açar; enkoder açıkken arka tıklamalar engellenir.'},
		}, example={'Örnek Uygulama: Pozisyon Kaydetme', '1. Grubu seçin -> Encoders -> Locate.\n2. Tilt ve Zoom ayarlayıp Position "+" ile 1.2s geçişle kaydedin.'}},
		tricks = {title='7. Hileler (Faz ve Simetri)', summary='Highlight, Groups, Blocks, Wings, Align ve Shuffle ile bozmadan dağıtma.', secs={
			{'Wings, Blocks ve Align', 'Groups tekrarlar, Blocks komşuları gruplar, Wings aynalar (-N dalgayı ters çevirir), Align simetrik yelpaze açar.'},
		}, example={'Örnek Uygulama: Simetrik X Yelpazesi', '1. 8 Wash seçin -> Tricks -> Wings = 2, Align = <>.\n2. Pan +25 çevirince iki taraf merkeze çapraz açılır.'}},
		color_spectrum = {title='8. Renk Havuzu (8 Yuva) ve Spektrum', summary='1..8 dilimli daire tasarımcısı, 5 dağılım modu ve canlı HSV tekerleği.', secs={
			{'8 Yuvalı Renk Tasarımcısı', '1..8 yuvalarına tıklayıp renk seçin (sağ tık temizler). Küçükten büyüğe sıralanıp pürüzsüz daire çizer. Modlar: align, pair, odd, even, blocks.'},
		}, example={'Örnek Uygulama: Üç Renkli Blok', '1. Renk "+" içinde 1\'e Camgöbeği, 3\'e Beyaz, 7\'ye Eflatun koyun.\n2. Alttan "blocks" seçip kaydedin.'}},
		effects = {title='9. Efektler, Dalgalar ve Hazırlar', summary='Seçili gruba özel 16 dalga formu, BPM bağlantısı, Ölçek ve Tetikleme.', secs={
			{'16 Dalga Formu', 'Sadece seçili grubu sürer: sine, cosine, wavy, pwm, bump, ramp+, random, swing. Genişlik, Faz 0..360 ve Relative/Absolute ayarı.'},
		}, example={'Örnek Uygulama: Merkezden Dimmer Dalgası', '1. Profil Grubu -> Efekt "+" -> Custom.\n2. dim, sine, Width 40, Phase 0..360, Wings 2, BPM 128, Relative.'}},
		steps = {title='10. Adımlar (ADSR Makrolar)', summary='Wait, Attack, Dwell, Decay zarflı ve temiz Revert özellikli tek atış sahneler.', secs={
			{'Step vs Effect', 'Efektler döngüde kalır; Adımlar tek sefer Attack -> Dwell -> Decay çalıştırır ve Revert ile eski haline temizce döner.'},
		}, example={'Örnek Uygulama: Boşluk Tuşu ile Blinder Vuruşu', '1. Blinders -> Adım "+" -> dim (0->100), Attack 0.04s, Dwell 0.2s, Decay 0.55s, Revert AÇIK -> Spacebar\'a atayın.'}},
		gobos = {title='11. Gobolar, Çıkartmalar, Zoom ve İris', summary='Geometrik desenler, çıkartmalar, 2B çizim, Zoom vs İris ve Raycast.', secs={
			{'Zoom, İris ve Raycast', 'Zoom genel koniyi açar, İris nokta çapını değiştirir (%5..100). Hakkında içindeki Tekil Raycast 100+ ışıkta performans için varsayılan kapalıdır.'},
		}, example={'Örnek Uygulama: Dönen Yıldız Tüneli', '1. Profile -> Octo Gobo (veya "+" ile yıldız çizin).\n2. Optic: Spin = 35, Zoom = 80, İris = %25.'}},
		textures = {title='12. Işın Dokuları ve Özel Işın', summary='Profile, Wash ve Lazerlerde Wrap, Stretch, Static doku akışı.', secs={
			{'Özel Işın Tasarımı', 'Texture "+" -> Create Custom Beam ile Texture ID*, Mod, Hız, Parlaklık ve Genişlik ayarlayın.'},
		}, example={'Örnek Uygulama: Hızlı Plazma Işını', '1. Doku "+" içinde kendi ID\'nizi girip Wrap, Hız 3.0, Emission 1 yapın.'}},
		lasers = {title='13. Lazerler (150 Efekt ve Kare)', summary='12 kategoride 150 hazır efekt, ara kare üreticili kare-kare editör.', secs={
			{'150 Efekt ve Kare Editörü', 'Lazer seçiliyken Efekt "+" hem 150 hazır efekti hem kare-kare editörü açar; 15 kanalı 12 ışına taşır ve ara kareleri otomatik tamamlar.'},
		}, example={'Örnek Uygulama: 18 FPS Lazer Tarama', '1. Lazer seçin -> Frame by Frame -> Kare 1 ve 2\'yi koyup Auto-Interpolate tıklayın (18 FPS).'}},
		gifs = {title='14. LED Ekranlar ve GIF Oluşturma', summary='Spritesheet dilimleme (FPR/Frames/Rows) ve çoklu ekran grubu oynatma.', secs={
			{'Spritesheet Ayarları', 'Ad*, Görsel ID*, FPS, FPR (sütun), Toplam Kare ve Satır (veya Auto) girin. Sağ tık -> Hedef Ekran Grubu ile her ekranda ayrı GIF oynatın.'},
		}, example={'Örnek Uygulama: 4x4 Hareketli Görsel', '1. 4x4 (16 kare) görsel yükleyin.\n2. GIF "+" -> "+": FPR = 4, Frames = 16, FPS = 20 girip "Ana Ekran" grubuna atayın.'}},
		hoists = {title='15. Vinçler ve Eğilen Truss Fiziği', summary='Çift vinçle asimetrik truss eğimi, düşüş sınırları ve pozisyon geçişleri.', secs={
			{'Fiziksel Truss Eğimi', 'Sol vinci indirirken sağ vinci sabit tutmak truss\'u gerçek zincir vinç gibi eğimli hale getirir.'},
		}, example={'Örnek Uygulama: Eğimli Ön Truss', '1. Hoist #1 yüksekliğini -10, #2\'yi 0 yapıp 2.5s geçişle kaydedin.'}},
		pyro = {title='16. Piroteknik ve Havai Fişekler', summary='Soğuk kıvılcım, alev, CO2, konfeti ve 2B çizimli roketler (Hold/Pulse/Rand).', secs={
			{'Ateşleme Modları', 'ON/OFF, HOLD, PULSE, RAND + Yükseklik ve Renk. Havai fişekte 2B kalp/yıldız çizip Crackle ekleyin.'},
		}, example={'Örnek Uygulama: CO2 Hold + Kalp Fişek', '1. CO2 için HOLD modu seçip "G" tuşuna atayın.\n2. Fişek "+" -> Çizim -> Kalp + Crackle -> Test Fırlatma.'}},
		faders = {title='17. Faderlar, Playback ve Show', summary='Reaktif .../Pencere/Yuva yolları, Cue listesi, ARM->REC Timecode ve 11 dil.', secs={
			{'Canlı Bağlantı ve Kayıt', 'BPM\'i canlı fader\'a bağlayın. Saat bırakınca uygular. Record Timecode\'a yazar; 10 sürüm geçmişi, 15 Geri Al (Oops) ve 11 dil mevcuttur.'},
		}, example={'Örnek Uygulama: Fader ile Canlı Tempo', '1. 60..180 arası "Tempo" faderı oluşturun.\n2. Efekt BPM -> Arama düğmesiyle "Tempo" yuvasını seçin.'}},
		migration = {title='18. Legacy Kit Aktarımı ve GPL-3.0', summary='Hakkında içinden 3 sayfalık sekmelere dönüştürme ve GPL-3.0 açık kaynak.', secs={
			{'İsteğe Bağlı Aktarım', 'Yalnızca "Legacy Kit İçe Aktar" basıldığında her armatür için 3 sayfalık sekme üretilir. Tamamı ücretsiz ve GPL-3.0 açık kaynaklıdır.'},
		}, example={'Örnek Uygulama: Eski Legacy Show\'u Taşıma', '1. Legacy Kit ve Blur\'u yan yana Play modunda açın.\n2. Hakkında -> Legacy Kit İçe Aktar -> Show\'u kaydedip eski kiti silin.'}},
	},
	id = {
		overview = {title='1. Ringkasan & Pengaturan', summary='Struktur Blur v1, Config.Settings, Whitelist, StreamingEnabled & Snapshot Peta.', secs={
			{'Struktur & Modul', '- Workspace.Blur.Core: Tema, Katalog, Bahasa & Bootstrap.\n- Config.Settings: Akses whitelist, autosave, bahasa.\n- Client BlurPools: Proyeksi gobo lantai otomatis di klien.'},
			{'Streaming & Snapshot Peta', 'Bootstrap memasang ModelStreamingMode = Persistent di Rig; ServerHost menyimpan ReplicatedStorage.BlurMapSnapshot untuk Editor 3D.'},
		}, example={'Contoh Kerja: Pengaturan Awal', '1. Buka Config.Settings.\n2. Ubah public = false, tambah UserId Anda & aktifkan autosave.\n3. Di Play, simpan lewat Extras -> Show File.'}},
		rig = {title='2. Rig & Deteksi Otomatis', summary='Penomoran 1..N, aturan folder use, dan pengelompokan Reducer.', secs={
			{'Deteksi Folder use', 'Taruh model 1, 2, 3... di Rig.main/hoist/pyro: use/lamps/beam (Profile), use/lamp (Wash/Par), use/pixels (Laser/Matrix), use/screen (Display GIF). Reducer menghemat FPS lampu padat.'},
		}, example={'Contoh Kerja: Menambah 8 Spot Baru', '1. Buat Rig.main.MySpot dengan model "1" sampai "8".\n2. Pastikan ada use/lamps/beam serta engsel Pan/Tilt.'}},
		canvas = {title='3. Kanvas, Tab & Halaman', summary='Kisi 16x8, 5 halaman per tab, mode layar Extend/Duplicate & Tema.', secs={
			{'Kisi 16x8 & Tampilan', 'Klik kanan dan seret di kotak kosong untuk menggambar jendela. Setiap tab punya 5 halaman; pilih Extend/Duplicate di Viewport serta wallpaper GIF di Lainnya -> Tema.'},
		}, example={'Contoh Kerja: Konsol 2 Layar', '1. Taruh Grup & Playback di Halaman 1 Console_1.\n2. Taruh Efek/Warna di Halaman 2 dan pilih Extend untuk Console_2.'}},
		select = {title='4. Memilih Lampu & Editor 3D', summary='Pilih lampu, cat urutan di peta 3D, dan gabungkan beberapa jenis model.', secs={
			{'Editor Tata Letak 3D', 'Select Fixtures -> model -> Launch Editor. Klik kanan untuk putar kamera, WASD+Q/E untuk terbang di BlurMapSnapshot, klik titik abu-abu menjadi putih 1..N. Tambah tipe lain lewat "add everything".'},
		}, example={'Contoh Kerja: Urutan Gelombang dari Tengah', '1. Di Editor 3D cat #4 & #5 dulu (1, 2), lalu ke arah luar #1 & #8.\n2. Efek fase 0..360 menyebar simetris dari tengah!'} },
		groups = {title='5. Membuat & Menggabung Grup', summary='Simpan pilihan, gabung banyak grup dengan Shift/Ctrl, dan edit blok grup.', secs={
			{'Gabung Beberapa Grup', 'Klik biasa mengganti pilihan. Tahan Shift atau Ctrl lalu klik grup lain untuk MENAMBAHkannya ke pilihan aktif! Lalu klik "+" untuk simpan jadi Grup Master.'},
		}, example={'Contoh Kerja: Gabung Spot Kiri/Kanan + Par', '1. Pilih "Spots L", tahan Shift dan klik "Spots R", lalu tambah Par.\n2. Simpan di "+" sebagai "Panggung Depan".'}},
		encoders = {title='6. Enkoder & Atribut', summary='Roda putar, 4 kategori atribut, Locate, Follow & blokir klik belakang.', secs={
			{'Kontrol Aman', 'Intensity, Optic (Zoom, Iris, Gobo, Spin), Position & Dynamic. Locate menyala putih 100%; latar di belakang panel terblokir.'},
		}, example={'Contoh Kerja: Simpan Posisi Sorot', '1. Pilih Grup -> Enkoder -> Locate.\n2. Atur Tilt & Zoom, lalu tekan "+" di jendela Posisi (fade 1.2d).'}},
		tricks = {title='7. Trik (Fase & Simetri)', summary='Highlight, Groups, Blocks, Wings, Align & Shuffle tanpa timpa preset.', secs={
			{'Wings, Blocks & Align', 'Groups mengulang pola, Blocks menyatukan tetangga, Wings mencerminkan (-N membalik gelombang), Align menyebar sudut secara halus.'},
		}, example={'Contoh Kerja: Kipas Pan Simetris', '1. Pilih 8 Wash -> Trik -> Wings = 2, Align = <>.\n2. Putar Pan +25 agar kiri & kanan menyilang ke tengah.'}},
		color_spectrum = {title='8. Pool Warna (8 Slot) & Spektrum', summary='Desainer 1..8 warna lingkaran, 5 mode distribusi & roda HSV.', secs={
			{'Desainer 8 Slot', 'Klik slot 1..8 untuk isi warna (klik kanan hapus). Selalu diurutkan terkecil ke terbesar. Mode: align, pair, odd, even, blocks.'},
		}, example={'Contoh Kerja: Pola Blok 3 Warna', '1. Di Warna "+" isi 1 Cyan, 3 Putih, 7 Magenta.\n2. Pilih mode "blocks" di bawah dan terapkan ke LED Bar.'}},
		effects = {title='9. Efek, Gelombang & Preset', summary='16 bentuk gelombang khusus grup terpilih, link BPM, Skala & pemicu.', secs={
			{'16 Gelombang & Lapisan', 'Hanya mengenai grup yang dipilih: sine, cosine, wavy, pwm, bump, ramp+, random, swing dengan Width, Fase 0..360 dan Skala Relatif/Absolut.'},
		}, example={'Contoh Kerja: Gelombang Dimmer Tengah', '1. Pilih Grup -> Efek "+" -> Custom.\n2. dim, sine, Width 40, Phase 0..360, Wings 2, BPM 128, Relative.'}},
		steps = {title='10. Langkah (Makro ADSR)', summary='Urutan satu kali tembak dengan Wait, Attack, Dwell, Decay & Revert bersih.', secs={
			{'Step vs Efek', 'Efek berulang terus; Langkah menjalankan Attack -> Dwell -> Decay sekali lalu kembali ke kondisi awal lewat Revert.'},
		}, example={'Contoh Kerja: Kilat Blinder di Spasi', '1. Blinders -> Langkah "+" -> dim (0->100), Attack 0.04d, Dwell 0.2d, Decay 0.55d, Revert ON -> atur tombol Space.'}},
		gobos = {title='11. Gobo, Stiker, Zoom & Iris', summary='Pola cincin, stiker, gambar 2D, Zoom vs Iris & Raycast Satuan.', secs={
			{'Zoom vs Iris & Raycast', 'Zoom melebarkan sudut cahaya utama; Iris mengatur ukuran titik gobo (5..100%). Raycast Satuan di Tentang mati secara bawaan demi FPS tinggi.'},
		}, example={'Contoh Kerja: Terowongan Bintang Berputar', '1. Pilih Profile -> Octo Gobo.\n2. Di Optic atur Spin = 35, Zoom = 80, Iris = 25%.'}},
		textures = {title='12. Tekstur Sorotan', summary='Efek Wrap, Stretch, Static di Profile/Laser & pembuat beam kustom.', secs={
			{'Pembuat Beam Kustom', 'Texture "+" -> Create Custom Beam untuk mengisi Texture ID*, Mode, Kecepatan, Kecerahan & Glow.'},
		}, example={'Contoh Kerja: Sorotan Plasma Cepat', '1. Tekstur "+" -> mode Wrap, Speed = 3.0, Emission = 1 pada Laser.'}},
		lasers = {title='13. Laser (150 Preset & Frame)', summary='150 preset 12 kategori, editor per-frame dengan interpolasi otomatis.', secs={
			{'150 Preset & Frame-by-Frame', 'Saat Laser terpilih, Efek "+" membuka 150 Preset dan Frame-by-Frame dengan pemetaan 12/15 sinar serta isi frame otomatis.'},
		}, example={'Contoh Kerja: Sapuan Laser 18 FPS', '1. Pilih Laser -> Frame by Frame -> buat Frame 1 & 2 -> Auto-Interpolate (18 FPS).'}},
		gifs = {title='14. Layar LED & Membuat GIF', summary='Memotong spritesheet (FPR/Frames/Rows) & putar berbeda di tiap Grup Layar.', secs={
			{'Pengaturan Spritesheet', 'Isi Nama*, Image ID*, FPS, FPR (kolom), Total Frames & Rows (atau Auto). Klik kanan -> Grup Layar Target untuk banyak layar sekaligus.'},
		}, example={'Contoh Kerja: Spritesheet 4x4 di Panggung', '1. Unggah gambar grid 4x4 (16 frame).\n2. GIF "+" -> "+": FPR = 4, Frames = 16, FPS = 20 -> target ke "Main Screen".'}},
		hoists = {title='15. Katrol & Fisika Truss Miring', summary='Memiringkan truss secara fisik memakai 2 katrol Rig.hoist & animasi.', secs={
			{'Kemiringan Truss Nyata', 'Menurunkan katrol kiri saja membuat truss miring realistis antara kedua motor tanpa melepas las.'},
		}, example={'Contoh Kerja: Memiringkan Truss Depan', '1. Atur Hoist #1 Height = -10 dan #2 = 0 -> simpan di Posisi dengan fade 2.5d.'}},
		pyro = {title='16. Piroteknik & Kembang Api', summary='Api dingin, semburan CO2, konfeti & roket gambar 2D mode Hold/Pulse/Rand.', secs={
			{'Mode Piro & Roket Kustom', 'ON/OFF, HOLD, PULSE, RAND + Tinggi & Warna. Kembang api mendukung preset atau gambar hati/bintang 2D dengan Crackle.'},
		}, example={'Contoh Kerja: CO2 Hold + Roket Hati', '1. CO2 di mode HOLD tombol "G".\n2. Kembang Api "+" -> Gambar -> Hati, Crackle ON -> Test Launch.'}},
		faders = {title='17. Fader, Playback & File Show', summary='Link reaktif .../Jendela/Slot, Cue Playback, ARM->REC Timecode & 11 Bahasa.', secs={
			{'Link Langsung & Rekam', 'Hubungkan BPM ke Fader. Jam aktif saat dilepas. Record merekam ke Timecode; ada 10 snapshot DataStore, 15 Undo (Oops) & 11 bahasa per user.'},
		}, example={'Contoh Kerja: Atur Tempo via Fader', '1. Buat Fader "Tempo" (60..180).\n2. Di Efek tekan BPM -> Cari -> pilih fader "Tempo".'}},
		migration = {title='18. Impor Legacy Kit & GPL-3.0', summary='Migrasi Legacy Kit menjadi tab 3 halaman & lisensi sumber terbuka GPL-3.0.', secs={
			{'Impor & Lisensi Terbuka', 'Menekan Impor Legacy Kit di Tentang mengubah aset Legacy Kit menjadi 3 halaman per lampu. Bebas & sumber terbuka di bawah GNU GPL-3.0.'},
		}, example={'Contoh Kerja: Pindah dari Legacy Kit ke Blur', '1. Taruh Legacy Kit & Blur di Workspace, lalu Play.\n2. Tentang -> Impor Legacy Kit -> simpan show dan hapus kit lama.'}},
	},
	nl = {
		overview = {title='1. Overzicht & Setup', summary='Blur v1 structuur, Config.Settings, Whitelist, Streaming & Kaart-snapshot.', secs={
			{'Architectuur & Mappen', '- Workspace.Blur.Core: Palet, thema, catalogi, talen & Bootstrap.\n- Config.Settings: Toegang, opslaan, bundels & standaardtaal.\n- Client BlurPools: Lokaal aangemaakt voor vloerprojecties.'},
			{'Streaming & Snapshot', 'Bootstrap zet ModelStreamingMode = Persistent direct op Rig-modellen; ServerHost maakt ReplicatedStorage.BlurMapSnapshot voor de 3D-editor.'},
		}, example={'Praktijkvoorbeeld: Eerste Podium-Setup', '1. Open Config.Settings.\n2. Zet public = false, voeg je UserId toe en zet autosave aan.\n3. Sla op via Showbestand in Play.'}},
		rig = {title='2. Rig & Autodetectie', summary='Nummering 1..N, use-map anatomie en Reducer licht-batching.', secs={
			{'Autodetectie via use', 'Plaats modellen 1, 2, 3... in Rig.main/hoist/pyro: use/lamps/beam (Profile), use/lamp (Wash/Par), use/pixels (Laser/LED), use/screen (Display). Reducer bundelt dichte pixels voor hoge FPS.'},
		}, example={'Praktijkvoorbeeld: 8 Nieuwe Spots Toevoegen', '1. Maak Rig.main.MySpot met modellen "1" t/m "8".\n2. Voeg use/lamps/beam + Pan/Tilt toe.'}},
		canvas = {title='3. Canvas, Tabs & Pagina\'s', summary='16x8 raster, 5 pagina\'s per tab, Extend/Duplicate viewports & Thema\'s.', secs={
			{'16x8 Raster & Thema\'s', 'Rechtsklik en sleep om vensters te tekenen. Elke tab heeft 5 pagina\'s. Wissel Extend/Duplicate in Scherm en stel achtergronden/verlopen in bij Overig -> Thema\'s.'},
		}, example={'Praktijkvoorbeeld: Dubbel Scherm', '1. Zet Groepen & Playback op Pagina 1 van Console_1.\n2. Zet Effecten op Pagina 2 en kies Extend voor Console_2.'}},
		select = {title='4. Selecteren & 3D Layout Editor', summary='Armaturen kiezen, 3D volgorde schilderen en meerdere modellen mengen.', secs={
			{'3D Layout Editor', 'Kies Select Fixtures -> model -> Launch Editor. Rechts-sleep om te draaien, vlieg met WASD+Q/E over BlurMapSnapshot en schilder grijze bollen wit (1..N). Gebruik "alles toevoegen" om types te mixen.'},
		}, example={'Praktijkvoorbeeld: Vanaf het Midden Schilderen', '1. Open 3D Editor voor 8 Profiles.\n2. Klik eerst midden #4 & #5 (1, 2), daarna buitenwaarts.\n3. Effecten lopen nu vanuit het midden naar buiten.'}},
		groups = {title='5. Groepen Opslaan & Combineren', summary='Selecties bewaren, meerdere groepen samenvoegen met Shift/Ctrl en bewerken.', secs={
			{'Groepen Combineren', 'Normaal klikken vervangt je selectie. Houd Shift of Ctrl ingedrukt en klik op extra Groepen om ze SAMEN TE VOEGEN! Bewaar het geheel via "+".'},
		}, example={'Praktijkvoorbeeld: Spots Links + Rechts + Pars', '1. Klik "Spots L", houd Shift in en klik "Spots R", voeg Pars toe.\n2. Sla op met "+" als "Volledig Front".'}},
		encoders = {title='6. Encoders & Attributen', summary='Draaiwielen, 4 pagina\'s, Locate, Follow en achtergrond-blokkering.', secs={
			{'Veilige Bediening', 'Intensity, Optic (Zoom, Iris, Gobo, Spin), Position & Dynamic. Locate geeft 100% wit licht; klikken achter de encoder wordt geblokkeerd.'},
		}, example={'Praktijkvoorbeeld: Positie Vastleggen', '1. Kies groep -> Encoders -> Locate.\n2. Stel Tilt & Zoom in en sla op bij Posities "+" met 1.2s fade.'}},
		tricks = {title='7. Trucs (Fase & Symmetrie)', summary='Highlight, Groups, Blocks, Wings, Align & Shuffle zonder presets te wissen.', secs={
			{'Wings, Blocks & Align', 'Groups herhaalt per N, Blocks synchroniseert buren, Wings spiegelt (-N keert golf om), Align waaiert waarden symmetrisch uit.'},
		}, example={'Praktijkvoorbeeld: Symmetrische X-Waaier', '1. Kies 8 Washes -> Trucs -> Wings = 2, Align = <>.\n2. Draai Pan +25 voor spiegelbeeld naar het midden.'}},
		color_spectrum = {title='8. Kleurpool (8 Vakken) & Spectrum', summary='1..8-kleuren cirkelontwerper, 5 verdelingsmodi en live HSV-wiel.', secs={
			{'8-Vaks Cirkelontwerper', 'Klik vakken 1..8 voor kleur (rechtsklik wist). Altijd oplopend gesorteerd als strakke taartcirkel. Modi: align, pair, odd, even, blocks.'},
		}, example={'Praktijkvoorbeeld: Driekleuren Blok', '1. Zet Cyaan in 1, Wit in 3, Magenta in 7.\n2. Kies "blocks" onderaan en pas toe op LED-bars.'}},
		effects = {title='9. Effecten, Golfvormen & Presets', summary='16 golfvormen op groepsbasis, BPM-koppeling, Schaal & Triggers.', secs={
			{'16 Golfvormen', 'Stuurt alleen je actieve groep: sine, cosine, wavy, pwm, bump, ramp+, random, swing met Width, Fase 0..360 en Relatief/Absoluut.'},
		}, example={'Praktijkvoorbeeld: Dimmergolf vanuit Midden', '1. Kies groep -> Effecten "+" -> Custom.\n2. dim, sine, Width 40, Phase 0..360, Wings 2, BPM 128, Relative.'}},
		steps = {title='10. Stappen (ADSR Macro\'s)', summary='Eenmalige reeksen met Wait, Attack, Dwell, Decay & zuivere Revert.', secs={
			{'Step vs Effect', 'Effecten loopen continu; Steps draaien eenmalig Attack -> Dwell -> Decay en herstellen via Revert.'},
		}, example={'Praktijkvoorbeeld: Blinder Flits op Spatie', '1. Blinders -> Stappen "+" -> dim (0->100), Attack 0.04s, Dwell 0.2s, Decay 0.55s, Revert AAN -> bind aan Spatie.'}},
		gobos = {title='11. Gobo\'s, Decals, Zoom & Iris', summary='Patronen, decals, 2D-tekenen, Zoom vs Iris & individuele Raycast.', secs={
			{'Optiek & Raycast', 'Zoom verbreedt de bundel, Iris schaalt de spotgrootte (5..100%). Individuele Raycast staat in Over standaard uit voor 100+ armaturen.'},
		}, example={'Praktijkvoorbeeld: Draaiende Stertunnel', '1. Profiles -> Octo Gobo.\n2. Optic: Spin = 35, Zoom = 80, Iris = 25%.'}},
		textures = {title='12. Straaltexturen & Eigen Stralen', summary='Wrap, Stretch en Static patronen op Profiles, Washes & Lasers.', secs={
			{'Eigen Bundels', 'In Texture "+" -> Create Custom Beam stel je Texture ID*, Mode, Speed, Brightness en Glow in.'},
		}, example={'Praktijkvoorbeeld: Snelle Plasmastraal', '1. Textuur "+" -> Mode Wrap, Speed = 3.0, Emission = 1.'}},
		lasers = {title='13. Lasers (150 Presets & Frames)', summary='150 presets in 12 stijlen, Frame-by-Frame editor met vloeiende tussenframes.', secs={
			{'150 Presets & Tussenframes', 'Met Lasers gekozen opent Effecten "+" 150 Presets en Frame-by-Frame (12/15-mapping + automatische beweging tussen frames).'},
		}, example={'Praktijkvoorbeeld: 18 FPS Laserwaaier', '1. Kies Lasers -> Frame by Frame -> stel Frame 1 & 2 in -> Auto-Interpolate bij 18 FPS.'}},
		gifs = {title='14. LED-Schermen & GIF Maken', summary='Spritesheets snijden (FPR/Frames/Rows) en tegelijk afspelen op Schermgroepen.', secs={
			{'Spritesheet Instellen', 'Vul Naam*, Image ID*, FPS, FPR (kolommen), Frames & Rows in (optioneel px breedte/hoogte). Rechtsklik -> Doelgroep Scherm voor gelijktijdige GIFs.'},
		}, example={'Praktijkvoorbeeld: 4x4 Spritesheet Maken', '1. Upload een 4x4 raster (16 frames).\n2. GIF "+" -> "+": FPR = 4, Frames = 16, FPS = 20 -> koppel aan "Main Screen".'}},
		hoists = {title='15. Takels & Kantelfysica', summary='Asymmetrisch kantelen van trusses met 2+ Rig.hoist motoren.', secs={
			{'Realistische Kanteling', 'Laat één takel zakken en de truss kantelt natuurgetrouw tussen de motoren zonder lassen te breken.'},
		}, example={'Praktijkvoorbeeld: Schuin Hangende Truss', '1. Zet Takel #1 op -10 en #2 op 0 -> sla Positie op met 2.5s fade.'}},
		pyro = {title='16. Pyrotechniek & Vuurwerk', summary='Koude vonken, vlammen, CO2, confetti & getekende 2D shells (Hold/Pulse/Rand).', secs={
			{'Modi & Vuurwerk Tekenen', 'ON/OFF, HOLD, PULSE & RAND + Hoogte & Kleur. Vuurwerk ondersteunt presets of 2D hart/ster met Crackle.'},
		}, example={'Praktijkvoorbeeld: CO2 Hold + Hart Shell', '1. CO2 op HOLD onder toets "G".\n2. Vuurwerk "+" -> Tekenen -> Hart, Crackle AAN -> Test Launch.'}},
		faders = {title='17. Faders, Playbacks & Show', summary='Reactieve .../Venster/Slot-paden, Cues, ARM->REC Timecode, Klok & 11 talen.', secs={
			{'Live Koppelen & Opnemen', 'Koppel BPM aan een fader. Klok werkt bij loslaten. Record schrijft Timecode; 10 DataStore-snapshots, 15x Undo & 11 talen per gebruiker.'},
		}, example={'Praktijkvoorbeeld: Live Tempo op Fader', '1. Maak Fader "Tempo" (60..180).\n2. Klik bij Effect BPM op het vergrootglas en kies "Tempo".'}},
		migration = {title='18. Legacy Kit Importer & GPL-3.0', summary='Legacy Kit omzetten naar 3-pagina tabs & open-source GNU GPL-3.0 overdracht.', secs={
			{'On-Demand Importer', 'Pas bij klik op Importeer Legacy Kit in Over zet Blur alles om in 3 pagina\'s per armatuur. Vrij onder GNU GPL-3.0.'},
		}, example={'Praktijkvoorbeeld: Legacy Show Overzetten', '1. Zet Legacy Kit en Blur naast elkaar en start Play.\n2. Over -> Importeer Legacy Kit -> sla op en verwijder de oude kit.'}},
	},
}
