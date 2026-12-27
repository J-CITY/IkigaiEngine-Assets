# Летняя поляна и горная река

Desktop-сцена открывается в редакторе через **Menu → Scenes → Summer Meadow**. Из корня проекта её можно запустить напрямую.

```powershell
.\out\windows\Debug\IkigaiEngine.exe --assets=assets --scene=/scenes/summer-meadow.json --render-backend=opengl --windowed
```

## Alpine River

Откройте **Menu → Scenes → Alpine River** или запустите сцену из корня проекта.

```powershell
.\out\windows\Debug\IkigaiEngine.exe --assets=assets --scene=/scenes/alpine-river.json --render-backend=opengl --windowed
```

Стартовая камера смотрит с цветущего склона на излучины реки. В [сцене](scenes/alpine-river.json) русло, берега и тропа хранятся в слоях правок **River channel**, **Gravel bars** и **Footpath to the river** компонента Surface. Объект **Glacier river** использует сетку и материал пака `ocean`. Уровень воды задаёт высота объекта, а волны и течение задаёт WaterComponent. При изменении высоты берега проверьте ограничения по высоте у растений и камней в **River valley foliage**.

Хребет и дальний хвойный лес собраны в одну фоновую модель. Материал `alpine-range.mat` рассчитывает снежный покров по высоте и наклону склона. Геометрия создана процедурно для этого проекта. Для повторной генерации из корня проекта нужны Python 3 и NumPy 2.

```powershell
python utils/assets/generate_alpine_range.py
```

Модель входит в локальный архив `demo_meadow` версии 7. Сверить её контрольную сумму можно по [binaries.lock.json](../binaries.lock.json).

## Ассеты

Подготовленные модели и текстуры находятся в папках `models/` и `textures/` этого пака. В `scenes/summer-meadow.json` компонент **Foliage** задаёт плотность, размер и оттенок каждого вида. Все семь групп деревьев растут на слое `Woodland`. Берёзы с низкими ветвями заполняют просветы между стволами буков. Группа `Woodland edge birch` растёт на высотах от −0,3 до 5 м, `Ridge birch` — от 2,5 до 11 м. Ели обрамляют тропу и повторяются на склонах.

Около 16:46 солнце видно между кронами над тропой. В компоненте **Environment** азимут `SunAzimuth` равен −91°, а угловой радиус диска `SunAngularRadius` составляет 0,015 радиана. Параметр `SunScattering` регулирует яркость лучей в просветах между ветвями. В этой сцене он равен 0,52. При нуле эффект отключён. `HeightFog` добавляет голубую дымку от 16 м. Её плотность уменьшается с высотой, максимальная непрозрачность составляет 26 %.

Мазки `Woodland floor and glade margins` задают пятна подлеска. На слое `Woodland` растут лещина, черника, папоротник и мох. Здесь же лежат опавшие ветки и крупные валуны. Слой `Flowers` выделяет группы роз, травы и плоских камней. Мазки `Meadow footpath` наносятся последними и снижают вероятность появления растений на тропе. У камней, мха и веток включён `AlignToNormal`, поэтому они повторяют уклон грунта. Восемь новых видов используют по одной модели с плавным исчезновением у границы видимости.

Изменение `Seed` у одного вида меняет его расположение. При изменении `Density` меняется и шаг сетки, по которой выбираются точки. Вокруг валунов мазки `FoliageDensity` снижают вероятность появления травы. Они действуют на все виды, включая камни. Сумма `MaxInstances` для всех 20 видов равна 20 000. Чтобы увеличить лимит одной группы, уменьшите лимит другой.

У буков и берёз три уровня детализации. Вблизи видна полная модель, на среднем расстоянии — упрощённая модель `-low.glb`, вдали — импостер с 12 ракурсами. Для тени импостера используется та же упрощённая модель. У ели на всех трёх уровнях используется геометрия. До 20 м видна `spruce-near.glb`, до 36 м — `spruce.glb`, до 140 м — `spruce-low.glb`. В `MaterialBindings` указаны имена слотов из соответствующего GLB.

Материалы деревьев используют `/shaders/meadow/tree.shader`. Параметр `tree_UBOu_Birch` выбирает профиль берёзы (1) или бука (0). Для ели `tree_UBOu_ConeProfile` включает конический профиль. Вершинный шейдер вычисляет затенение в локальных координатах модели. У лиственных деревьев он учитывает положение вершины внутри кроны и расстояния до 12 групп ветвей. Параметр `tree_UBOu_NormalBlend` задаёт силу отклонения нормалей листьев от исходного направления, `tree_UBOu_Occlusion` — степень затенения внутри кроны. На коре и ветках `NormalBlend` равен нулю.

У каждого вида дерева своя пара карт цвета и нормалей ствола. Второй слой `Detail` добавляет мелкий рельеф из общего скана Tree Bark 03. `Tiling` задаёт число повторов скана на единицу UV. Шейдер использует карту высот этого же слоя для затенения углублений. Параметр `AmbientOcclusion` задаёт долю рассеянного света, которая достигает самых глубоких трещин. В тени кроны на освещённость влияет и ориентация поверхности относительно яркой части неба. Гладкая нормаль ствола задаёт широкий переход света, нормаль коры уточняет освещённость отдельных выступов.

Дескрипторы `textures/meadow/*.texture` включают mip-уровни. Карты стволов повторяются по U и V. У карт цвета и нормалей бука и карты цвета берёзы 12 уровней при размере 2048×2048. У карты нормалей берёзы и обеих карт ели 11 уровней при размере 1024×1024. Листья и хвоя используют вырез по альфе в основном проходе и при построении карты теней.

У зелёной травы `grass` до 4,5 м и у сухой `grass-dry` до 7 м видны отдельные изогнутые травинки. На большей дистанции каждый пучок представлен тремя пересекающимися плоскостями с вырезом по альфе. Густые куртины `grass-blades` на слое `Flowers` используют плоские пучки до 17 м и постепенно исчезают на последних 4 м. Параметр `FadeDistance` задаёт длину этого затухания у границы видимости. Смена модели на расстоянии `Lods[].Distance` происходит сразу.

Ближние модели `grass-near.glb` и `grass-dry-near.glb` состоят из непрозрачных изогнутых листьев и колосков. У зелёного пучка 55 листьев и 511 треугольников, у сухого — 10 листьев и 238 треугольников. Шейдер `/shaders/meadow/grass.shader` использует координату U для оттенка и рисунка жилки, а V — для высоты внутри пучка. Когда лист на экране сужается до пикселя, жилка плавно исчезает. Основание темнее вершины. Направленные вверх нормали сохраняются с обеих сторон листа.

Дальние модели OBJ используют текстуры Poly Haven. В `textures/meadow/` для плоских пучков и цветов 384×384 задано 9 mip-уровней. В OpenGL это включает фильтрацию между уровнями. Для зелёной травы `AlphaCutoff` равен 0,33, для сухой — 0,23.

В прозрачных областях этих PNG цвет чёрный. При фильтрации края он смешивается с цветом растения. В материалах дальних пучков травы и цветов параметр `data_UBOu_PremultipliedAlbedo` включает деление RGB на альфу до перевода цвета в линейное пространство. Вырез по альфе и тени используют исходную альфу.

Параметр `ShadowDistance` задаёт дальность от камеры в метрах для объектов, отбрасывающих тени. Зелёная трава участвует в проходе теней до 13 м, сухая — до 9 м, `grass-blades` — до 10 м, разнотравье и люпин — до 17 м. Взрослые буки и берёзы отбрасывают тени до 74 м, молодые деревья и берёзы на опушке — до 54 м, берёзы на гребне — до 60 м, ели — до 64 м.

Для каждого каскада солнечных теней движок отбирает экземпляры, чьи границы пересекают область карты теней в проекции источника света. Запас на изгиб травы и ветвей учитывает движение на ветру.

## Материалы для своего Terrain

1. Выберите объект с компонентом **Terrain** и откройте **Inspector → Surface materials**. Оставьте от одного до четырёх слоёв. Чтобы добавить слой, нажмите **Add layer**.
2. В поле **Material asset** каждого слоя укажите путь к материалу из пака. Для травы используйте `/materials/meadow/meadow-floor.mat`, для лесной подстилки — `/materials/meadow/woodland-floor.mat`, для цветочной поляны — `/materials/meadow/flower-bank.mat`, для тропы — `/materials/meadow/path.mat`.
3. Включите **Smooth coating transitions** и нажмите **Apply and regenerate**.

Параметр **Texture height influence** регулирует, насколько карта высоты `disp` влияет на смешивание соседних слоёв. Карта меняет границу между покрытиями. Геометрия рельефа остаётся прежней.

## Источники

- Бук, берёза, ель и разнотравье — tevy. [European Beech](https://tevy.dev/models/european-beech) · [Silver Birch](https://tevy.dev/models/silver-birch) · [Norway Spruce](https://tevy.dev/models/norway-spruce) · [Wildflower Patch](https://tevy.dev/models/wildflower-patch)
- Подлесок и камни — tevy. [Hazel Shrub](https://tevy.dev/models/hazel-shrub) · [Bilberry Bush](https://tevy.dev/models/bilberry-bush) · [Bracken Fern](https://tevy.dev/models/bracken-fern) · [Dead Branches](https://tevy.dev/models/dead-branches) · [Granite River Boulder](https://tevy.dev/models/granite-river-boulder) · [Half Buried Boulder](https://tevy.dev/models/half-buried-boulder) · [Moss Tufts](https://tevy.dev/models/moss-tufts) · [Red Rose Bush](https://tevy.dev/models/red-rose-bush)
- Для дальних пучков зелёной и сухой травы использованы две формы одного набора Poly Haven. [Grass Medium 01](https://polyhaven.com/a/grass_medium_01)
- Для стволов бука использована кора дзельквы, для ели — кора сосны. Charlotte Baglioni — [Japanese Zelkova Bark](https://polyhaven.com/a/japanese_zelkova_bark). Dimitrios Savva — [Pine Bark](https://polyhaven.com/a/pine_bark).
- Кора берёзы — TextureCan. [Birch Tree Bark Texture (Wood 0027)](https://www.texturecan.com/details/221/)
- Мелкий рельеф коры всех трёх пород взят из скана Rob Tuytel. [Tree Bark 03](https://polyhaven.com/a/tree_bark_03)
- Для ландшафта использованы три набора Poly Haven. Charlotte Baglioni — [Leafy Grass](https://polyhaven.com/a/leafy_grass). Rob Tuytel — [Forest Ground 01](https://polyhaven.com/a/forrest_ground_01) и [Grass Path 2](https://polyhaven.com/a/grass_path_2).
- Фиолетовые соцветия — Mint. [Purple Lupine Flowers](https://mint.gg/free-3d-models/purple-lupine-flowers)

Авторы распространяют перечисленные исходники по [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). [Лицензия Poly Haven](https://polyhaven.com/license) · [Лицензия TextureCan](https://www.texturecan.com/terms/)

## Восстановление ближних моделей травы

Из корня проекта выполните команду с установленным Python 3. Скрипт процедурно строит оба GLB и выводит их SHA-256 для сверки с [binaries.lock.json](../binaries.lock.json).

```powershell
python utils/assets/generate_meadow_grass.py
```

## Восстановление моделей и текстур ели

Из корня проекта запустите команду с установленными Python 3 и Node.js.

```powershell
python utils/assets/restore_meadow_spruce.py
```

Скрипт загружает три модели Norway Spruce версии 1, распаковывает геометрию, переносит трансформации узлов в вершины и извлекает четыре карты из LOD1. Перед записью он сверяет SHA-256 всех семи файлов с [binaries.lock.json](../binaries.lock.json).

## Восстановление подлеска и камней

С теми же зависимостями из корня проекта выполните команду.

```powershell
python utils/assets/restore_meadow_spruce.py --glade
```

Скрипт использует `lod1.glb` версии 1 для семи моделей tevy и версии 2 для `dead-branches`. При подготовке геометрии камни заглубляются на 12 и 4 см до масштабирования экземпляров. Скрипт проверяет SHA-256 восьми GLB и двадцати PNG. Для восстановления из локальных исходников передайте `--source` с путём к папке, содержащей `three-0.186.1.tgz` и восемь GLB с именами из ссылок выше, например `hazel-shrub.glb`.

## Восстановление текстур коры

В версии 6 пака `demo_meadow` сохраните исходные файлы без перекодирования в `textures/meadow/` внутри пака. Карты цвета содержат данные sRGB, карты нормалей OpenGL — линейные данные с зелёным каналом +Y.

| Имя в паке | Исходный файл |
| --- | --- |
| `beech-bark-diff.jpg` | [japanese_zelkova_bark_diff_2k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/japanese_zelkova_bark/japanese_zelkova_bark_diff_2k.jpg) |
| `beech-bark-nor_gl.jpg` | [japanese_zelkova_bark_nor_gl_2k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/japanese_zelkova_bark/japanese_zelkova_bark_nor_gl_2k.jpg) |
| `birch-bark-diff.jpg` | `wood_0027_color_2k.jpg` из [архива 2K](https://www.texturecan.com/downloads/wood_0027/wood_0027_2k_fW4TSp.zip) |
| `birch-bark-nor_gl.png` | `wood_0027_normal_opengl_1k.png` из [архива 1K](https://www.texturecan.com/downloads/wood_0027/wood_0027_1k_RX4LjN.zip) |
| `spruce-bark-diff.jpg` | [pine_bark_diff_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/pine_bark/pine_bark_diff_1k.jpg) |
| `spruce-bark-nor_gl.jpg` | [pine_bark_nor_gl_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/pine_bark/pine_bark_nor_gl_1k.jpg) |

Для слоя `Detail` используются ещё два оригинальных JPEG 1024×1024 из набора Tree Bark 03.

- `bark-detail.jpg` — карта нормалей OpenGL с зелёным каналом +Y. [tree_bark_03_nor_gl_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/tree_bark_03/tree_bark_03_nor_gl_1k.jpg)
- `bark-cavity.jpg` — карта высоты. Чем меньше значение красного канала, тем глубже трещина. [tree_bark_03_disp_1k.jpg](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/tree_bark_03/tree_bark_03_disp_1k.jpg)

Сверьте SHA-256 восьми файлов с разделом `packs.demo_meadow.files` в [binaries.lock.json](../binaries.lock.json).

## Восстановление текстур ландшафта

Для каждого набора используются оригинальные JPEG 1024×1024. Карта `diff` хранит цвет в sRGB. Остальные карты содержат линейные данные. В `nor_gl` зелёный канал соответствует +Y, в `arm` каналы RGB задают затенение, шероховатость и металличность, а `disp` задаёт высоту.

Если в локальном паке уже есть модели и растительность, недостающие карты можно восстановить из Poly Haven. Для каждого имени из `leafy_grass`, `forrest_ground_01`, `grass_path_2` и каждой карты из `diff`, `nor_gl`, `arm`, `disp` адрес имеет вид

```text
https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/{имя}/{имя}_{карта}_1k.jpg
```

Сохраните файлы как `textures/meadow/terrain/{имя}_{карта}.jpg` в этом паке. Для `forrest_ground_01_diff` используется уже имеющийся `textures/meadow/soil.jpg` с тем же SHA-256. Сверьте хеши по разделу `packs.demo_meadow.files` в [binaries.lock.json](../binaries.lock.json). Чтобы проверить весь комплект из корня проекта, выполните

```powershell
python utils/assets/sync_packs.py verify demo_meadow
```
