--[[
  translated documentation pages for the newer blur v1 systems (topics 19 to 25 :
  3d cascading, visuals & node graph, audio & eq, drones, cams, macros & crowd,
  management & security) across all 10 non-english languages , merged live by Docs.lua
]]
return {
	es = {
		cascade3d = {title='19. Cascada 3D', summary='Ondas espaciales 3D desde emisores móviles con formas, degradados, bloques abiertos y faders.', secs={
			{'Emisores y Gizmos 3D', 'Abre Efectos "+" -> 3D Cascading. Usa Seleccionar, Mover (flechas X/Y/Z) y Rotar (anillos) en el visor 3D. Clic derecho arrastra cámara, rueda hace zoom y WASD + Q/E vuela.'},
			{'Formas, Modo Píxel y Color', 'Elige Sphere, Box, Plane, Cross, Diamond o Cylinder y trayectorias animadas. Alterna Main (por luminaria) vs Píxel (por celda 3D), y Degradado vs Bloque Abierto (colores puros sin mezcla). Vincula faders para empuje manual, mezcla, velocidad o radio.'},
		}, example={'Ejemplo: Onda Manual en Fader', '1. Crea un efecto 3D Cascading y coloca el emisor en el centro del escenario.\n2. En Target & Faders vincula Progress a un fader y acepta.\n3. Sube y baja el fader para barrer la onda 3D manualmente.'}},
		nodegraph = {title='20. Visuales y Grafo de Nodos', summary='Presets procedurales, grafo de 7 familias (TOP/CHOP/SOP/POP/DAT/MAT/COMP) y proyección multi-ángulo.', secs={
			{'Presets y Grafo de Nodos', 'En una ventana Visuales pulsa "+" -> Presets, Visual Presets o Node Graph. Arrastra encabezados para mover nodos, mantén la rueda central para mover el lienzo y conecta OUT -> IN.'},
			{'Proyección y Calidad', 'Usa stageUnfold, spatialSlice, cylindrical, perWall o fitEach para pantallas en cualquier ángulo. Ajusta resolución (96..384) y Smooth/Crisp.'},
		}, example={'Ejemplo: Visual Reactivo al Audio', '1. Abre Visuales "+" -> Visual Presets -> FFT Spectrum Wall.\n2. Reproduce una canción en Songs y ajusta el brillo con el Grand Master.'}},
		audio = {title='21. Audio, Altavoces y EQ', summary='Pool de canciones, mezcla EQ en tiempo real, filtros por nodos y bandas reactivas.', secs={
			{'Canciones y Altavoces', 'Agrupa los altavoces en Rig.main.speakers (1, 2, 3...) y carga pistas por ID en la ventana Songs. Controla volumen y EQ en tiempo real con faders sin pulsar aceptar.'},
			{'Filtros y Audio-Reactivo', 'Crea cadenas de filtros en la ventana Filter. En cualquier Efecto selecciona bandas de audio (sub, mid, peak) para iluminar al ritmo.'},
		}, example={'Ejemplo: Luces al Ritmo del Bajo', '1. Reproduce tu canción en Songs.\n2. Crea un Efecto de Dimmer y enlaza su rango a la banda audio/sub.'}},
		drones = {title='22. Drones', summary='Enjambres numerados en Rig.drones con formaciones 3D, grupos y enlace de color.', secs={
			{'Configuración y Grupos', 'Coloca drones numerados (1, 2, 3...) dentro de Rig.drones. Agrupa drones en Seleccionar Luminarias para dar formaciones distintas a cada grupo.'},
			{'Control de Vuelo', 'Usa Launch, Hold, Morph y RTH para despegar, cambiar figuras suavemente y aterrizar con seguridad.'},
		}, example={'Ejemplo: Transición de Esfera a Hélice', '1. Crea una ventana Drones y pulsa Launch.\n2. Cambia entre formaciones y enlaza el color al pool Sweep L/H.'}},
		cams = {title='23. Cámaras de Transmisión', summary='Ventana 2D/3D de cámaras, Watch Cam, vuelo libre, sincronización de vista y rutas Bezier.', secs={
			{'Ver y Grabar Cámaras', 'Abre una ventana Cams, cambia entre vista 2D y 3D, vuela con WASD o activa Sync Player View para copiar tu cámara actual y guarda cues.'},
			{'Transiciones y Barra Watch', 'Pulsa Watch Cam para emitir en vivo (Esc para salir). Configura fundidos blanco/negro, Letterbox, Auto-FOV y rutas multipunto.'},
		}, example={'Ejemplo: Barrido Cinematográfico', '1. Guarda dos posiciones de cámara en Cams.\n2. Crea un cue con ruta Bezier y activa Watch Cam.'}},
		macros = {title='24. Macros y Público', summary='Macros de nodos para automatizar todo el rig y pulseras luminosas sincronizadas del público.', secs={
			{'Macros por Nodos', 'En una ventana Macros pulsa "+" para encadenar acciones: seleccionar grupos, cambiar atributos/colores, lanzar efectos, pirotecnia, fuegos o audio.'},
			{'Pulseras del Público', 'En Crowd activa ondas espaciales (arriba/abajo, izquierda/derecha, diagonales), ajusta el fader de ancho y enlaza el color a cualquier luminaria.'},
		}, example={'Ejemplo: Macro de Drop', '1. Crea un Macro con Select Group -> Set Color -> Toggle Effect -> Pyro.\n2. Asigna un atajo de teclado con clic derecho -> Keybind.'}},
		management = {title='25. Gestión y Seguridad', summary='Roles de operadores, etiquetas/gamepasses, barreras Rig.security, bloqueo de show y comandos.', secs={
			{'Roles y Barreras', 'Abre Extras -> Management para gestionar operadores, roles con restricciones por pool, etiquetas por Gamepass y barreras invisibles en Rig.security.'},
			{'Bloqueo y Comandos', 'Activa Show Mode Lock para evitar cambios accidentales en vivo y usa comandos integrados o la búsqueda rápida (F2 / ~).'},
		}, example={'Ejemplo: Acceso VIP', '1. Coloca una parte en Rig.security y asígnale el rol VIP en Management.\n2. Solo usuarios con el rol o Gamepass VIP podrán cruzar la barrera.'}},
	},
	ru = {
		cascade3d = {title='19. 3D Каскад', summary='Пространственные 3D-волны от эмиттеров с формами, градиентами, блоками и фейдерами.', secs={
			{'Эмиттеры и 3D-гизмо', 'Откройте Эффекты "+" -> 3D Cascading. Используйте Select, Move (стрелки X/Y/Z) и Rotate (кольца). ПКМ вращает камеру, колесо приближает, WASD + Q/E полёт.'},
			{'Формы, Пиксели и Цвета', '6 форм (Sphere, Box, Plane, Cross, Diamond, Cylinder) и пути движения. Режим Main (прибор) или Pixel (каждый пиксель). Gradient (плавный) или Open Block (чистые цвета без смешивания).'},
		}, example={'Пример: Ручной прогон волны', '1. Создайте 3D Cascading по центру сцены.\n2. Привяжите Progress к фейдеру в Target & Faders и двигайте фейдер.'}},
		nodegraph = {title='20. Визуалы и Граф узлов', summary='Процедурные пресеты, граф 7 семейств и проекция на любые экраны.', secs={
			{'Пресеты и Узлы', 'В окне Visuals нажмите "+" -> Presets, Visual Presets или Node Graph. Перетаскивайте узлы за заголовок, панорамируйте колесом мыши и соединяйте OUT -> IN.'},
			{'Проекция и Качество', 'Режимы stageUnfold, spatialSlice, cylindrical, perWall и fitEach работают с экранами под любым углом. Выберите разрешение и Smooth/Crisp.'},
		}, example={'Пример: Аудио-реактивный экран', '1. В Visuals нажмите "+" -> Visual Presets -> FFT Spectrum Wall.\n2. Включите трек в Songs.'}},
		audio = {title='21. Аудио, Колонки и EQ', summary='Пул треков, эквалайзер в реальном времени, фильтры и звукореактивный свет.', secs={
			{'Треки и Колонки', 'Разместите колонки в Rig.main.speakers (1, 2, 3...) и добавьте треки по ID в Songs. Регулируйте громкость и EQ слайдерами в реальном времени.'},
			{'Фильтры и Реакция', 'Собирайте цепочки фильтров в окне Filter. В эффектах привязывайте каналы audio/sub, mid или peak.'},
		}, example={'Пример: Свет под бас', '1. Запустите трек в Songs.\n2. В эффекте Dimmer выберите полосу audio/sub.'}},
		drones = {title='22. Дроны', summary='Рой дронов в Rig.drones с 3D-формациями, группами и привязкой цвета.', secs={
			{'Группы и Модели', 'Поместите модели (1, 2, 3...) в Rig.drones. Группируйте дроны через Выбор приборов для независимых фигур.'},
			{'Управление полётом', 'Используйте Launch, Hold, Morph и RTH для взлёта, перестроений и безопасной посадки.'},
		}, example={'Пример: Перестроение роя', '1. Откройте окно Drones и нажмите Launch.\n2. Выбирайте фигуры и свяжите цвет с Sweep L/H.'}},
		cams = {title='23. Камеры трансляции', summary='2D/3D окно камер, режим Watch Cam, свободный полёт и маршруты Безье.', secs={
			{'Настройка камер', 'Переключайтесь между 2D и 3D в Cams, летайте WASD или включите Sync Player View для сохранения ракурса.'},
			{'Эфир и Переходы', 'Нажмите Watch Cam (Esc для выхода). Настройте затемнение, Letterbox, Auto-FOV и плавные пути.'},
		}, example={'Пример: Пролёт камеры', '1. Сохраните 2 точки в окне Cams.\n2. Создайте маршрут Безье и нажмите Watch Cam.'}},
		macros = {title='24. Макросы и Зал', summary='Узловые макросы для всего рига и синхронные браслеты зрителей.', secs={
			{'Узловые макросы', 'В окне Macros нажмите "+" и соедините команды: выбор группы, цвет, атрибуты, эффекты, пиротехника, салюты и аудио.'},
			{'Браслеты зала (Crowd)', 'Выбирайте волны по залу, регулируйте ширину волны фейдером и привязывайте цвет к приборам.'},
		}, example={'Пример: Макрос на дроп', '1. Соберите Select Group -> Set Color -> Toggle Effect -> Pyro.\n2. Привяжите клавишу через ПКМ -> Keybind.'}},
		management = {title='25. Управление и Защита', summary='Роли, теги/геймпассы, барьеры Rig.security, блокировка шоу и команды.', secs={
			{'Роли и Барьеры', 'В Extras -> Management настройте роли операторов, ограничения окон, VIP-теги и невидимые барьеры Rig.security.'},
			{'Блокировка и Команды', 'Show Mode Lock защищает макет во время шоу. Используйте встроенные команды и быстрый поиск (F2 / ~).'},
		}, example={'Пример: VIP-зона', '1. Добавьте деталь в Rig.security и назначьте роль VIP в Management.\n2. Пройти смогут только игроки с ролью или Gamepass.'}},
	},
	hi = {
		cascade3d = {title='19. 3D कैस्केडिंग', summary='3D एमिटर से रियल-टाइम स्थानिक तरंगें, आकार, ग्रेडिएंट, ओपन ब्लॉक और फेडर नियंत्रण।', secs={
			{'एमिटर और 3D गिज़्मो', 'Effects "+" -> 3D Cascading खोलें। 3D व्यूपोर्ट में Select, Move (X/Y/Z तीर) और Rotate (रिंग) का उपयोग करें। राइट-ड्रैग से घुमाएं और WASD + Q/E से उड़ें।'},
			{'आकार, पिक्सेल और रंग', '6 आकार (Sphere, Box, Plane, Cross, Diamond, Cylinder) और एनिमेटेड पथ। Main (पूरा फिक्स्चर) या Pixel (प्रत्येक सेल) चुनें। Gradient या बिना मिश्रण वाला Open Block चुनें।'},
		}, example={'उदाहरण: फेडर से तरंग चलाना', '1. 3D Cascading बनाकर एमिटर को स्टेज के बीच रखें।\n2. Target & Faders में Progress को फेडर से जोड़ें और फेडर स्लाइड करें।'}},
		nodegraph = {title='20. विज़ुअल्स और नोड ग्राफ़', summary='प्रोसीजरल प्रीसेट, 7-फैमिली नोड ग्राफ़ और मल्टी-एंगल डिस्प्ले मैपिंग।', secs={
			{'प्रीसेट और नोड्स', 'Visuals "+" -> Presets, Visual Presets या Node Graph खोलें। नोड हेडर खींचें, मध्य बटन से कैनवास पैन करें और OUT -> IN जोड़ें।'},
			{'प्रोजेक्शन और गुणवत्ता', 'किसी भी कोण पर डिस्प्ले के लिए stageUnfold, spatialSlice, cylindrical, perWall या fitEach चुनें।'},
		}, example={'उदाहरण: म्यूज़िक रिएक्टिव वॉल', '1. Visuals "+" -> Visual Presets -> FFT Spectrum Wall चुनें।\n2. Songs में गाना चलाएं।'}},
		audio = {title='21. ऑडियो, स्पीकर और EQ', summary='सॉन्ग पूल, रियल-टाइम EQ स्लाइडर, फिल्टर नोड्स और ऑडियो-रिएक्टिव लाइट्स।', secs={
			{'गाने और स्पीकर', 'Rig.main.speakers में स्पीकर (1, 2, 3...) रखें और Songs में ऑडियो ID जोड़ें। EQ और वॉल्यूम को सीधे स्लाइडर से बदलें।'},
			{'फिल्टर और ऑडियो बैंड', 'Filter में नोड चेन बनाएं और Effects में audio/sub, mid या peak बैंड चुनें।'},
		}, example={'उदाहरण: बेस पर लाइट पल्स', '1. Songs में गाना शुरू करें।\n2. Dimmer इफेक्ट में audio/sub बैंड लिंक करें।'}},
		drones = {title='22. ड्रोन', summary='Rig.drones में क्रमांकित ड्रोन, 3D आकृतियाँ, ग्रुपिंग और रंग लिंक।', secs={
			{'सेटअप और ग्रुप', 'Rig.drones में 1, 2, 3... मॉडल रखें और Select Fixtures से ड्रोन ग्रुप बनाएं।'},
			{'उड़ान नियंत्रण', 'Launch, Hold, Morph और RTH से ड्रोन उड़ाएं, आकृति बदलें और सुरक्षित लैंड कराएं।'},
		}, example={'उदाहरण: ड्रोन शो', '1. Drones विंडो खोलें और Launch दबाएं।\n2. आकृतियां बदलें और रंग को Sweep L/H से जोड़ें।'}},
		cams = {title='23. ब्रॉडकास्ट कैमरे', summary='2D/3D कैम विंडो, Watch Cam, फ्री फ्लाई, प्लेयर व्यू सिंक और बेज़ियर पाथ।', secs={
			{'कैमरा क्यू बनाएं', 'Cams विंडो में 2D/3D बदलें, WASD से उड़ें या Sync Player View से वर्तमान व्यू सेव करें।'},
			{'लाइव व्यू और ट्रांज़िशन', 'Watch Cam दबाएं (बाहर आने के लिए Esc)। फेड, Letterbox और Auto-FOV सेट करें।'},
		}, example={'उदाहरण: स्मूथ कैमरा स्वीप', '1. दो कैमरा क्यू सेव करें।\n2. बेज़ियर पाथ चुनें और Watch Cam चलाएं।'}},
		macros = {title='24. मैक्रो और क्राउड', summary='पूरे रिग के लिए नोड मैक्रो और दर्शकों के सिंक ग्लोस्टिक/बैंड।', secs={
			{'नोड मैक्रो', 'Macros "+" में ग्रुप, रंग, इफेक्ट, पाइरो, आतिशबाजी और ऑडियो को एक साथ जोड़ें।'},
			{'क्राउड बैंड', 'Crowd में दिशात्मक तरंगें चलाएं, चौड़ाई फेडर बदलें और रंग को फिक्स्चर से लिंक करें।'},
		}, example={'उदाहरण: ड्रॉप मैक्रो', '1. Select Group -> Set Color -> Toggle Effect -> Pyro जोड़ें।\n2. राइट-क्लिक -> Keybind से शॉर्टकट सेट करें।'}},
		management = {title='25. प्रबंधन और सुरक्षा', summary='रोल, टैग/गेमपास, Rig.security बैरियर, शो लॉक और कमांड।', secs={
			{'रोल और बैरियर', 'Extras -> Management में ऑपरेटर रोल, पूल अनुमतियां, गेमपास टैग और Rig.security अदृश्य दीवारें प्रबंधित करें।'},
			{'लॉक और कमांड', 'लाइव शो में Show Mode Lock चालू करें और F2 / ~ से क्विक सर्च उपयोग करें।'},
		}, example={'उदाहरण: VIP रूम बैरियर', '1. Rig.security में पार्ट रखें और Management में VIP रोल दें।\n2. केवल VIP खिलाड़ी ही अंदर जा सकेंगे।'}},
	},
	ro = {
		cascade3d = {title='19. Cascadă 3D', summary='Unde spațiale 3D din emițători cu forme, gradiente, blocuri pure și fadere.', secs={
			{'Emițători și Gizmo 3D', 'Deschide Effects "+" -> 3D Cascading. Folosește Select, Move (săgeți X/Y/Z) și Rotate (inele) în viewport-ul 3D. Click dreapta rotește, WASD + Q/E zboară.'},
			{'Forme, Pixeli și Culori', '6 forme (Sphere, Box, Plane, Cross, Diamond, Cylinder) și mișcări animate. Comută Main (per corp) vs Pixel (per celulă) și Gradient vs Open Block (culori pure fără amestec).'},
		}, example={'Exemplu: Undă pe Fader', '1. Creează un efect 3D Cascading în centrul scenei.\n2. Leagă Progress de un fader și mișcă-l manual.'}},
		nodegraph = {title='20. Vizuale și Graf Noduri', summary='Preseturi procedurale, graf pe 7 familii și proiecție pe orice ecrane.', secs={
			{'Preseturi și Noduri', 'În Visuals apasă "+" -> Presets, Visual Presets sau Node Graph. Trage nodurile, pan cu rotița și conectează OUT -> IN.'},
			{'Proiecție și Calitate', 'Moduri stageUnfold, spatialSlice, cylindrical, perWall și fitEach pentru ecrane la orice unghi.'},
		}, example={'Exemplu: Perete FFT', '1. În Visuals alege Visual Presets -> FFT Spectrum Wall.\n2. Pornește o piesă în Songs.'}},
		audio = {title='21. Audio, Boxe și EQ', summary='Pool melodii, EQ în timp real, lanțuri de filtre și lumini reactive.', secs={
			{'Melodii și Boxe', 'Pune boxele în Rig.main.speakers (1, 2, 3...) și adaugă ID-uri în Songs. Reglează EQ live direct din fadere.'},
			{'Filtre și Audio-Reactiv', 'Construiește efecte în Filter și leagă benzile audio/sub, mid sau peak în Effects.'},
		}, example={'Exemplu: Lumini pe Bas', '1. Pornește muzica în Songs.\n2. Leagă un efect Dimmer de banda audio/sub.'}},
		drones = {title='22. Drone', summary='Roiuri numerotate în Rig.drones cu formații 3D, grupuri și culori sincronizate.', secs={
			{'Configurare și Grupuri', 'Adaugă drone (1, 2, 3...) în Rig.drones și grupează-le din Select Fixtures.'},
			{'Control Zbor', 'Folosește Launch, Hold, Morph și RTH pentru decolare, tranziții și aterizare.'},
		}, example={'Exemplu: Spectacol Drone', '1. Deschide Drones și apasă Launch.\n2. Schimbă formațiile și leagă culoarea la Sweep L/H.'}},
		cams = {title='23. Camere Broadcast', summary='Fereastră 2D/3D, Watch Cam, zbor liber, sincronizare jucător și trasee Bezier.', secs={
			{'Salvare Cadre', 'Comută 2D/3D în Cams, zboară cu WASD sau activează Sync Player View.'},
			{'Difuzare Live', 'Apasă Watch Cam (Esc pentru ieșire). Configurează fade, Letterbox și Auto-FOV.'},
		}, example={'Exemplu: Traseu Bezier', '1. Salvează două camere în Cams.\n2. Creează un traseu și apasă Watch Cam.'}},
		macros = {title='24. Macro-uri și Public', summary='Macro-uri pe noduri pentru întreg rig-ul și brățări sincronizate.', secs={
			{'Macro-uri Nodale', 'În Macros "+" combină grupuri, culori, efecte, pyro, artificii și audio într-o singură comandă.'},
			{'Brățări Public (Crowd)', 'Lansează valuri direcționale, ajustează lățimea și leagă culoarea de luminile scenei.'},
		}, example={'Exemplu: Macro Drop', '1. Conectează Select Group -> Set Color -> Toggle Effect -> Pyro.\n2. Adaugă o tastă cu click dreapta -> Keybind.'}},
		management = {title='25. Management și Securitate', summary='Roluri, tag-uri/gamepass, bariere Rig.security, blocare show și comenzi.', secs={
			{'Roluri și Bariere', 'În Extras -> Management configurează roluri, restricții pe ferestre, tag-uri VIP și bariere în Rig.security.'},
			{'Blocare și Comenzi', 'Activează Show Mode Lock în live și folosește F2 / ~ pentru căutare rapidă.'},
		}, example={'Exemplu: Zonă VIP', '1. Adaugă o barieră în Rig.security și atribuie rolul VIP în Management.\n2. Doar jucătorii VIP pot trece.'}},
	},
	zh = {
		cascade3d = {title='19. 3D 级联波纹', summary='通过3D发射器产生空间波纹，支持多种形状、渐变、纯色块和推杆控制。', secs={
			{'3D 发射器与变换工具', '在效果池点击 "+" -> 3D Cascading。使用选择、移动(X/Y/Z箭头)和旋转(圆环)工具。右键拖动旋转视角，滚轮缩放，WASD+Q/E飞行。'},
			{'形状、像素模式与颜色', '支持球体、方形、平面、十字、菱形、圆柱6种形状和动态路径。支持主灯(Main)或逐像素(Pixel)模式，渐变(Gradient)或无混色硬切块(Open Block)，并可绑定推杆。'},
		}, example={'示例：推杆手动推波', '1. 创建 3D Cascading 并将发射器放在舞台中央。\n2. 在 Target & Faders 中将 Progress 绑定到推杆，推动推杆即可手动扫描。'}},
		nodegraph = {title='20. 视觉与节点图', summary='程序化视觉预设、7大节点家族与多角度屏幕映射。', secs={
			{'预设与节点图', '在视觉窗口点击 "+" -> Presets、Visual Presets 或 Node Graph。拖动标题移动节点，按住鼠标中键平移画布，连接 OUT -> IN。'},
			{'投影与画质', '提供 stageUnfold、spatialSlice、cylindrical、perWall、fitEach 映射模式，支持自定义分辨率与 Smooth/Crisp。'},
		}, example={'示例：音频频谱大屏', '1. 在 Visuals 点击 "+" -> Visual Presets -> FFT Spectrum Wall。\n2. 在 Songs 播放音乐即可联动。'}},
		audio = {title='21. 音频、音响与均衡器', summary='歌曲池、实时推杆EQ、节点滤波器链和音频响应灯光。', secs={
			{'歌曲与音响分组', '将音响按 1, 2, 3... 放入 Rig.main.speakers，在 Songs 输入音频ID。通过实时推杆调节音量与EQ。'},
			{'滤波与声光联动', '在 Filter 中连接音频效果节点；在灯光效果中选择 audio/sub、mid 或 peak 频段实现声控。'},
		}, example={'示例：低音触发调光', '1. 在 Songs 播放歌曲。\n2. 新建 Dimmer 效果并将范围绑定到 audio/sub。'}},
		drones = {title='22. 无人机编队', summary='Rig.drones 编号机群、3D编队变换、分组控制与颜色联动。', secs={
			{'编号与分组', '将无人机模型按 1, 2, 3... 放入 Rig.drones，可在灯具选择中分组独立控制。'},
			{'飞行控制', '使用 Launch、Hold、Morph 和 RTH 完成起飞、平滑变换阵型和安全返航。'},
		}, example={'示例：编队切换', '1. 打开 Drones 窗口点击 Launch。\n2. 切换阵型并将颜色链接至 Sweep L/H。'}},
		cams = {title='23. 导播摄像机', summary='2D/3D 摄像机窗口、Watch Cam 监看、自由飞行与贝塞尔路径。', secs={
			{'机位设置', '在 Cams 中切换 2D/3D，使用 WASD 飞行或开启 Sync Player View 同步玩家视角保存机位。'},
			{'直播切换', '点击 Watch Cam 进入画面（Esc 退出），支持黑白淡入淡出、宽银幕黑边与自动焦距。'},
		}, example={'示例：电影感运镜', '1. 保存两个机位。\n2. 创建贝塞尔路径并点击 Watch Cam。'}},
		macros = {title='24. 宏与观众荧光棒', summary='全系统节点宏与全场同步观众手环波浪效果。', secs={
			{'节点宏', '在 Macros 点击 "+" 串联分组、属性、颜色、效果、冷焰火、烟花与音频动作。'},
			{'观众手环 (Crowd)', '支持多方向空间扫光、宽度推杆调节，并可实时跟随灯具颜色。'},
		}, example={'示例：高潮一键宏', '1. 串联 Select Group -> Set Color -> Toggle Effect -> Pyro。\n2. 右键 -> Keybind 绑定快捷键。'}},
		management = {title='25. 管理与权限安全', summary='角色权限、标签/通行证、Rig.security 隐形墙、演出锁定与指令。', secs={
			{'角色与隐形屏障', '在 Extras -> Management 设置操作员角色、窗口限制、Gamepass 标签及 Rig.security 屏障。'},
			{'演出锁与快捷指令', '开启 Show Mode Lock 防止误触，按 F2 / ~ 打开快速搜索与指令。'},
		}, example={'示例：VIP 区域权限', '1. 在 Rig.security 放置屏障部件并在 Management 绑定 VIP 角色。\n2. 仅 VIP 玩家可通过。'}},
	},
	pt = {
		cascade3d = {title='19. Cascata 3D', summary='Ondas espaciais 3D a partir de emissores com formas, gradientes, blocos puros e faders.', secs={
			{'Emissores e Gizmos 3D', 'Abra Effects "+" -> 3D Cascading. Use Select, Move (setas X/Y/Z) e Rotate (anéis) no viewport 3D. Botão direito orbita e WASD + Q/E voa.'},
			{'Formas, Pixels e Cores', '6 formas (Sphere, Box, Plane, Cross, Diamond, Cylinder) e rotas animadas. Alterne Main vs Pixel e Gradient vs Open Block (blocos puros sem mistura). Vincule faders ao vivo.'},
		}, example={'Exemplo: Onda no Fader', '1. Crie um 3D Cascading no centro do palco.\n2. Vincule Progress a um fader e deslize manualmente.'}},
		nodegraph = {title='20. Visuais e Grafo de Nós', summary='Presets procedurais, grafo de 7 famílias e projeção multi-ângulo.', secs={
			{'Presets e Nós', 'Em Visuals clique "+" -> Presets, Visual Presets ou Node Graph. Arraste nós, mova o canvas com o botão do meio e conecte OUT -> IN.'},
			{'Projeção e Qualidade', 'Modos stageUnfold, spatialSlice, cylindrical, perWall e fitEach para painéis em qualquer ângulo.'},
		}, example={'Exemplo: Parede FFT', '1. Em Visuals escolha Visual Presets -> FFT Spectrum Wall.\n2. Toque uma música em Songs.'}},
		audio = {title='21. Áudio, Caixas e EQ', summary='Pool de músicas, EQ em tempo real, filtros por nós e luz reativa ao som.', secs={
			{'Músicas e Caixas', 'Coloque caixas em Rig.main.speakers (1, 2, 3...) e adicione IDs em Songs. Ajuste EQ e volume ao vivo pelos faders.'},
			{'Filtros e Áudio-Reativo', 'Monte cadeias em Filter e use bandas audio/sub, mid ou peak nos efeitos.'},
		}, example={'Exemplo: Luz no Grave', '1. Dê play em Songs.\n2. Vincule um efeito Dimmer à banda audio/sub.'}},
		drones = {title='22. Drones', summary='Enxames numerados em Rig.drones com formações 3D, grupos e cor sincronizada.', secs={
			{'Grupos e Rig', 'Coloque drones (1, 2, 3...) em Rig.drones e crie grupos em Select Fixtures.'},
			{'Controle de Voo', 'Use Launch, Hold, Morph e RTH para decolar, transformar figuras e pousar.'},
		}, example={'Exemplo: Show de Drones', '1. Abra Drones e clique em Launch.\n2. Alterne formações e vincule cores ao Sweep L/H.'}},
		cams = {title='23. Câmeras Broadcast', summary='Janela 2D/3D, Watch Cam, voo livre, sincronia com jogador e rotas Bezier.', secs={
			{'Posições de Câmera', 'Alterne 2D/3D em Cams, voe com WASD ou ative Sync Player View para gravar cues.'},
			{'Transmissão Live', 'Clique Watch Cam (Esc para sair). Ajuste fade, Letterbox e Auto-FOV.'},
		}, example={'Exemplo: Movimento Bezier', '1. Salve duas câmeras em Cams.\n2. Crie uma rota Bezier e ative Watch Cam.'}},
		macros = {title='24. Macros e Plateia', summary='Macros por nós para todo o rig e pulseiras sincronizadas da plateia.', secs={
			{'Macros por Nós', 'Em Macros "+" conecte grupos, cores, atributos, efeitos, pyro, fogos e áudio.'},
			{'Pulseiras (Crowd)', 'Execute varreduras espaciais, ajuste a largura no fader e vincule a cor aos refletores.'},
		}, example={'Exemplo: Macro de Drop', '1. Conecte Select Group -> Set Color -> Toggle Effect -> Pyro.\n2. Defina uma tecla em clique direito -> Keybind.'}},
		management = {title='25. Gestão e Segurança', summary='Cargos, tags/gamepasses, barreiras Rig.security, trava de show e comandos.', secs={
			{'Cargos e Barreiras', 'Em Extras -> Management gerencie cargos, restrições de janela, tags VIP e paredes invisíveis em Rig.security.'},
			{'Trava e Comandos', 'Ative Show Mode Lock ao vivo e use F2 / ~ para busca rápida.'},
		}, example={'Exemplo: Área VIP', '1. Coloque uma peça em Rig.security e atribua o cargo VIP em Management.\n2. Apenas VIPs atravessam.'}},
	},
	de = {
		cascade3d = {title='19. 3D-Kaskade', summary='Räumliche 3D-Wellen von Emittern mit Formen, Verläufen, harten Farbblöcken und Fadern.', secs={
			{'Emitter & 3D-Gizmos', 'Öffne Effects "+" -> 3D Cascading. Nutze Select, Move (X/Y/Z-Pfeile) und Rotate (Ringe) im 3D-Viewport. Rechtsklick dreht die Kamera, WASD + Q/E fliegt.'},
			{'Formen, Pixel & Farbe', '6 Formen (Sphere, Box, Plane, Cross, Diamond, Cylinder) und animierte Pfade. Wähle Main vs Pixel sowie Gradient vs Open Block (reine Farben ohne Mischung). Binde Fader live.'},
		}, example={'Beispiel: Welle per Fader', '1. Erstelle eine 3D-Kaskade in der Bühnenmitte.\n2. Verknüpfe Progress mit einem Fader und schiebe die Welle manuell.'}},
		nodegraph = {title='20. Visuals & Node-Graph', summary='Prozedurale Presets, 7-Familien-Node-Graph und Multi-Winkel-Mapping.', secs={
			{'Presets & Nodes', 'In Visuals "+" -> Presets, Visual Presets oder Node Graph. Ziehe Nodes am Kopf, schwenke mit mittlerer Maustaste und verbinde OUT -> IN.'},
			{'Projektion & Qualität', 'Modi stageUnfold, spatialSlice, cylindrical, perWall und fitEach für beliebig gewinkelte Displays.'},
		}, example={'Beispiel: FFT-Spektrum', '1. Wähle in Visuals "+" -> Visual Presets -> FFT Spectrum Wall.\n2. Starte einen Song in Songs.'}},
		audio = {title='21. Audio, Lautsprecher & EQ', summary='Song-Pool, Echtzeit-EQ-Fader, Filter-Nodes und musikreaktives Licht.', secs={
			{'Songs & Lautsprecher', 'Lege Lautsprecher in Rig.main.speakers (1, 2, 3...) an und lade IDs in Songs. Steuere Lautstärke und EQ direkt per Fader.'},
			{'Filter & Sound-to-Light', 'Erstelle Filterketten in Filter und binde audio/sub, mid oder peak in Effekten ein.'},
		}, example={'Beispiel: Bass-Dimmer', '1. Starte einen Track in Songs.\n2. Verknüpfe einen Dimmer-Effekt mit audio/sub.'}},
		drones = {title='22. Drohnen', summary='Nummerierte Schwärme in Rig.drones mit 3D-Formationen, Gruppen und Farblink.', secs={
			{'Gruppen & Setup', 'Platziere Modelle (1, 2, 3...) in Rig.drones und gruppiere sie in Select Fixtures.'},
			{'Flugsteuerung', 'Steuere Start, Halten, Formationen und Rückkehr mit Launch, Hold, Morph und RTH.'},
		}, example={'Beispiel: Drohnenshow', '1. Öffne Drones und klicke Launch.\n2. Wechsle Formationen und kopple die Farbe an Sweep L/H.'}},
		cams = {title='23. Broadcast-Kameras', summary='2D/3D-Kamera-Fenster, Watch Cam, Freiflug, Spieler-Sync und Bezier-Pfade.', secs={
			{'Kameras speichern', 'Wechsle in Cams zwischen 2D und 3D, fliege mit WASD oder nutze Sync Player View.'},
			{'Live-Ansicht', 'Klicke Watch Cam (Esc zum Beenden). Nutze Fades, Letterbox und Auto-FOV.'},
		}, example={'Beispiel: Kamerafahrt', '1. Speichere zwei Kamerapositionen.\n2. Erstelle einen Bezier-Pfad und starte Watch Cam.'}},
		macros = {title='24. Makros & Publikum', summary='Node-Makros für das gesamte Rig und synchronisierte Publikums-Leuchtarmbänder.', secs={
			{'Node-Makros', 'Verkette in Macros "+" Gruppen, Farben, Attribute, Effekte, Pyro, Feuerwerk und Audio.'},
			{'Publikum (Crowd)', 'Starte Richtungswellen, stelle die Breite per Fader ein und kopple die Farbe an Scheinwerfer.'},
		}, example={'Beispiel: Drop-Makro', '1. Verbinde Select Group -> Set Color -> Toggle Effect -> Pyro.\n2. Per Rechtsklick -> Keybind eine Taste zuweisen.'}},
		management = {title='25. Verwaltung & Sicherheit', summary='Rollen, Tags/Gamepasses, Rig.security-Barrieren, Show-Sperre und Befehle.', secs={
			{'Rollen & Barrieren', 'Verwalte in Extras -> Management Operator-Rollen, Fensterrechte, VIP-Tags und unsichtbare Wände in Rig.security.'},
			{'Sperre & Befehle', 'Nutze Show Mode Lock für Live-Sicherheit und F2 / ~ für die Schnellsuche.'},
		}, example={'Beispiel: VIP-Bereich', '1. Platziere ein Part in Rig.security und weise in Management die VIP-Rolle zu.\n2. Nur VIPs können passieren.'}},
	},
	tr = {
		cascade3d = {title='19. 3D Kaskad', summary='3D yayıcılardan uzamsal dalgalar, şekiller, gradyanlar, saf renk blokları ve fader kontrolü.', secs={
			{'Yayıcılar ve 3D Gizmo', 'Effects "+" -> 3D Cascading açın. 3D görünümde Select, Move (X/Y/Z okları) ve Rotate (halkalar) kullanın. Sağ tıkla döndürün, WASD + Q/E ile uçun.'},
			{'Şekiller, Piksel ve Renk', '6 şekil (Sphere, Box, Plane, Cross, Diamond, Cylinder) ve hareket yolları. Main veya Pixel modu, Gradient veya karışmayan Open Block seçin ve fader bağlayın.'},
		}, example={'Örnek: Fader ile Dalga İtme', '1. Sahne ortasında 3D Cascading oluşturun.\n2. Target & Faders içinde Progress değerini bir fadere bağlayın.'}},
		nodegraph = {title='20. Görseller ve Düğüm Grafiği', summary='Prosedürel hazır ayarlar, 7 aileli düğüm grafiği ve çok açılı ekran eşleme.', secs={
			{'Hazır Ayarlar ve Düğümler', 'Visuals "+" -> Presets, Visual Presets veya Node Graph açın. Başlıktan sürükleyin, orta tuşla kaydırın ve OUT -> IN bağlayın.'},
			{'Projeksiyon ve Kalite', 'Her açıdaki ekranlar için stageUnfold, spatialSlice, cylindrical, perWall ve fitEach modlarını kullanın.'},
		}, example={'Örnek: Ses Tepkili Duvar', '1. Visuals "+" -> Visual Presets -> FFT Spectrum Wall seçin.\n2. Songs penceresinde müzik başlatın.'}},
		audio = {title='21. Ses, Hoparlör ve EQ', summary='Şarkı havuzu, gerçek zamanlı EQ faderları, filtre düğümleri ve sese duyarlı ışıklar.', secs={
			{'Şarkılar ve Hoparlörler', 'Hoparlörleri Rig.main.speakers (1, 2, 3...) içine koyun, Songs içine ID ekleyin. EQ ve sesi anlık faderlarla ayarlayın.'},
			{'Filtreler ve Ses Bantları', 'Filter içinde düğüm zinciri kurun ve efektlerde audio/sub, mid veya peak bağlayın.'},
		}, example={'Örnek: Bas Tepkili Işık', '1. Songs ile müziği çalın.\n2. Dimmer efektinde audio/sub bandını seçin.'}},
		drones = {title='22. Dronelar', summary='Rig.drones içinde numaralı dronelar, 3D formasyonlar, gruplar ve renk bağlantısı.', secs={
			{'Kurulum ve Gruplar', 'Rig.drones içine 1, 2, 3... modellerini yerleştirin ve Select Fixtures ile gruplayın.'},
			{'Uçuş Kontrolü', 'Kalkış, bekleme, formasyon geçişi ve iniş için Launch, Hold, Morph ve RTH kullanın.'},
		}, example={'Örnek: Drone Gösterisi', '1. Drones penceresini açıp Launch basın.\n2. Formasyon değiştirip rengi Sweep L/H ile bağlayın.'}},
		cams = {title='23. Yayın Kameraları', summary='2D/3D kamera penceresi, Watch Cam, serbest uçuş, oyuncu eşitleme ve Bezier yolları.', secs={
			{'Kamera Kaydetme', 'Cams içinde 2D/3D geçin, WASD ile uçun veya Sync Player View ile mevcut açıyı kaydedin.'},
			{'Canlı İzleme', 'Watch Cam ile izleyin (Esc ile çıkın). Geçişler, Letterbox ve Auto-FOV ayarlayın.'},
		}, example={'Örnek: Sinematik Geçiş', '1. İki kamera noktası kaydedin.\n2. Bezier yolu seçip Watch Cam başlatın.'}},
		macros = {title='24. Makrolar ve Seyirci', summary='Tüm sistem için düğüm makroları ve senkronize seyirci ışıkları.', secs={
			{'Düğüm Makroları', 'Macros "+" ile grup seçimi, renk, efekt, pyro, havai fişek ve sesi tek akışta birleştirin.'},
			{'Seyirci Bileklikleri (Crowd)', 'Yönlü dalgalar çalıştırın, genişliği faderla ayarlayın ve rengi ışıklara bağlayın.'},
		}, example={'Örnek: Drop Makrosu', '1. Select Group -> Set Color -> Toggle Effect -> Pyro bağlayın.\n2. Sağ tık -> Keybind ile tuş atayın.'}},
		management = {title='25. Yönetim ve Güvenlik', summary='Roller, etiket/gamepass, Rig.security bariyerleri, şov kilidi ve komutlar.', secs={
			{'Roller ve Bariyerler', 'Extras -> Management içinden operatör rolleri, pencere izinleri, VIP etiketleri ve Rig.security engellerini yönetin.'},
			{'Kilit ve Komutlar', 'Canlı yayında Show Mode Lock açın ve hızlı arama için F2 / ~ kullanın.'},
		}, example={'Örnek: VIP Alanı', '1. Rig.security içine bir parça ekleyin ve Management içinden VIP rolü verin.\n2. Yalnızca VIP oyuncular geçebilir.'}},
	},
	id = {
		cascade3d = {title='19. Kaskade 3D', summary='Riak spasial 3D dari pemancar dengan bentuk, gradien, blok murni, dan kontrol fader.', secs={
			{'Pemancar & Gizmo 3D', 'Buka Effects "+" -> 3D Cascading. Gunakan Select, Move (panah X/Y/Z), dan Rotate (cincin) di viewport 3D. Klik kanan untuk orbit, WASD + Q/E untuk terbang.'},
			{'Bentuk, Piksel & Warna', '6 bentuk (Sphere, Box, Plane, Cross, Diamond, Cylinder) dan jalur gerak. Pilih Main atau Pixel, serta Gradient atau Open Block (warna murni tanpa campur). Hubungkan fader.'},
		}, example={'Contoh: Dorong Gelombang Fader', '1. Buat 3D Cascading di tengah panggung.\n2. Hubungkan Progress ke fader di Target & Faders lalu geser manual.'}},
		nodegraph = {title='20. Visual & Graf Node', summary='Preset prosedural, graf 7 keluarga, dan pemetaan layar multi-sudut.', secs={
			{'Preset & Node', 'Di Visuals klik "+" -> Presets, Visual Presets, atau Node Graph. Seret judul node, geser kanvas dengan klik tengah, dan sambungkan OUT -> IN.'},
			{'Proyeksi & Kualitas', 'Pilih stageUnfold, spatialSlice, cylindrical, perWall, atau fitEach untuk layar di sudut mana pun.'},
		}, example={'Contoh: Dinding Spektrum FFT', '1. Di Visuals klik "+" -> Visual Presets -> FFT Spectrum Wall.\n2. Putar lagu di Songs.'}},
		audio = {title='21. Audio, Speaker & EQ', summary='Pool lagu, EQ fader waktu nyata, rantai filter node, dan lampu reaktif suara.', secs={
			{'Lagu & Speaker', 'Taruh speaker di Rig.main.speakers (1, 2, 3...) dan masukkan ID lagu di Songs. Atur EQ dan volume langsung lewat fader.'},
			{'Filter & Reaktif Audio', 'Buat rantai efek di Filter dan pilih pita audio/sub, mid, atau peak di Effects.'},
		}, example={'Contoh: Lampu Ikut Bass', '1. Putar musik di Songs.\n2. Tautkan efek Dimmer ke pita audio/sub.'}},
		drones = {title='22. Drone', summary='Kawanan bernomor di Rig.drones dengan formasi 3D, grup, dan tautan warna.', secs={
			{'Pengaturan & Grup', 'Letakkan model (1, 2, 3...) di Rig.drones dan kelompokkan lewat Select Fixtures.'},
			{'Kontrol Terbang', 'Gunakan Launch, Hold, Morph, dan RTH untuk lepas landas, ubah bentuk, dan mendarat.'},
		}, example={'Contoh: Pertunjukan Drone', '1. Buka jendela Drones dan klik Launch.\n2. Ganti formasi lalu tautkan warna ke Sweep L/H.'}},
		cams = {title='23. Kamera Siaran', summary='Jendela 2D/3D, Watch Cam, terbang bebas, sinkronisasi pemain, dan jalur Bezier.', secs={
			{'Simpan Sudut Kamera', 'Ubah 2D/3D di Cams, terbang dengan WASD, atau aktifkan Sync Player View.'},
			{'Tayang Langsung', 'Klik Watch Cam (Esc untuk keluar). Atur fade, Letterbox, dan Auto-FOV.'},
		}, example={'Contoh: Sapuan Kamera Halus', '1. Simpan dua posisi kamera.\n2. Buat jalur Bezier lalu aktifkan Watch Cam.'}},
		macros = {title='24. Makro & Penonton', summary='Makro node untuk seluruh rig dan gelang cahaya penonton tersinkron.', secs={
			{'Makro Node', 'Di Macros "+" rangkai pemilihan grup, warna, atribut, efek, pyro, kembang api, dan audio.'},
			{'Gelang Penonton (Crowd)', 'Jalankan sapuan arah, atur lebar fader, dan tautkan warna ke lampu panggung.'},
		}, example={'Contoh: Makro Drop', '1. Sambungkan Select Group -> Set Color -> Toggle Effect -> Pyro.\n2. Klik kanan -> Keybind untuk tombol cepat.'}},
		management = {title='25. Manajemen & Keamanan', summary='Peran, tag/gamepass, penghalang Rig.security, kunci pertunjukan, dan perintah.', secs={
			{'Peran & Penghalang', 'Di Extras -> Management atur peran operator, batasan jendela, tag VIP, dan dinding tak terlihat di Rig.security.'},
			{'Kunci & Perintah', 'Aktifkan Show Mode Lock saat tampil dan tekan F2 / ~ untuk pencarian cepat.'},
		}, example={'Contoh: Area VIP', '1. Letakkan part di Rig.security dan beri peran VIP di Management.\n2. Hanya pemain VIP yang bisa lewat.'}},
	},
	nl = {
		cascade3d = {title='19. 3D-Cascade', summary='Ruimtelijke 3D-golven vanuit emitters met vormen, verlopen, harde kleurblokken en faders.', secs={
			{'Emitters & 3D-Gizmos', 'Open Effects "+" -> 3D Cascading. Gebruik Select, Move (X/Y/Z-pijlen) en Rotate (ringen) in de 3D-viewport. Rechtsklik draait, WASD + Q/E vliegt.'},
			{'Vormen, Pixels & Kleur', '6 vormen (Sphere, Box, Plane, Cross, Diamond, Cylinder) en animatiepaden. Kies Main of Pixel, en Gradient of Open Block (pure kleuren zonder menging). Koppel faders live.'},
		}, example={'Voorbeeld: Golf via Fader', '1. Maak een 3D Cascading in het midden van het podium.\n2. Koppel Progress aan een fader in Target & Faders en schuif handmatig.'}},
		nodegraph = {title='20. Visuals & Node-Graaf', summary='Procedurele presets, 7-familie node-graaf en projectie op elke schermopstelling.', secs={
			{'Presets & Nodes', 'Klik in Visuals "+" -> Presets, Visual Presets of Node Graph. Versleep nodes, pan met middelste muisknop en verbind OUT -> IN.'},
			{'Projectie & Kwaliteit', 'Gebruik stageUnfold, spatialSlice, cylindrical, perWall of fitEach voor schermen onder elke hoek.'},
		}, example={'Voorbeeld: FFT-Spectrumwand', '1. Kies in Visuals "+" -> Visual Presets -> FFT Spectrum Wall.\n2. Start muziek in Songs.'}},
		audio = {title='21. Audio, Speakers & EQ', summary='Song-pool, realtime EQ-faders, filterketens en geluidsgestuurd licht.', secs={
			{'Songs & Speakers', 'Plaats speakers in Rig.main.speakers (1, 2, 3...) en voeg ID-nummers toe in Songs. Bedien EQ en volume direct met faders.'},
			{'Filters & Audiobanden', 'Bouw ketens in Filter en koppel audio/sub, mid of peak in effecten.'},
		}, example={'Voorbeeld: Bas-Dimmer', '1. Start een track in Songs.\n2. Koppel een Dimmer-effect aan audio/sub.'}},
		drones = {title='22. Drones', summary='Genummerde zwermen in Rig.drones met 3D-formaties, groepen en kleurlink.', secs={
			{'Opstelling & Groepen', 'Plaats modellen (1, 2, 3...) in Rig.drones en groepeer ze via Select Fixtures.'},
			{'Vluchtbeheer', 'Gebruik Launch, Hold, Morph en RTH voor opstijgen, wisselen en landen.'},
		}, example={'Voorbeeld: Droneshow', '1. Open Drones en klik Launch.\n2. Wissel formaties en koppel de kleur aan Sweep L/H.'}},
		cams = {title='23. Broadcast-Camera\'s', summary='2D/3D-cameravenster, Watch Cam, vrij vliegen, speler-sync en Bezier-paden.', secs={
			{'Camera-cues', 'Wissel 2D/3D in Cams, vlieg met WASD of zet Sync Player View aan om standpunten op te slaan.'},
			{'Live Meekijken', 'Klik Watch Cam (Esc om te stoppen). Stel fades, Letterbox en Auto-FOV in.'},
		}, example={'Voorbeeld: Bezier-Beweging', '1. Sla twee cameraposities op.\n2. Maak een Bezier-pad en klik Watch Cam.'}},
		macros = {title='24. Macro\'s & Publiek', summary='Node-macro\'s voor de hele rig en gesynchroniseerde publieksbandjes.', secs={
			{'Node-Macro\'s', 'Koppel in Macros "+" groepen, kleuren, attributen, effecten, pyro, vuurwerk en audio.'},
			{'Publieksbandjes (Crowd)', 'Start richtinggolven, regel de breedte met de fader en koppel kleuren aan lampen.'},
		}, example={'Voorbeeld: Drop-Macro', '1. Verbind Select Group -> Set Color -> Toggle Effect -> Pyro.\n2. Wijs een toets toe via rechtsklik -> Keybind.'}},
		management = {title='25. Beheer & Beveiliging', summary='Rollen, tags/gamepasses, Rig.security-barrières, showvergrendeling en commando\'s.', secs={
			{'Rollen & Barrières', 'Beheer in Extras -> Management operatorrollen, vensterrechten, VIP-tags en onzichtbare muren in Rig.security.'},
			{'Vergrendeling & Commando\'s', 'Zet Show Mode Lock aan tijdens shows en gebruik F2 / ~ voor snel zoeken.'},
		}, example={'Voorbeeld: VIP-Ruimte', '1. Plaats een part in Rig.security en ken de VIP-rol toe in Management.\n2. Alleen VIP-spelers kunnen doorlopen.'}},
	},
}
