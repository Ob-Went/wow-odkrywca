<p align="center"><img src="media/logo.png" width="200" alt="Groundtruth"></p>

# Groundtruth

**World of Warcraft: Forever** addon (1.60.x, interface 16001). Formerly **Odkrywca**.

🇬🇧 Records only the herbs, ore veins and chests **you gathered yourself** and shows them on the world map, with statistics. No pre-made database – your map fills up as you explore, just like the old days.

🇵🇱 Zapisuje tylko te zioła, rudy i skrzynie, które **sam zebrałeś**, pokazuje je na mapie świata i liczy statystyki. Bez gotowej bazy danych – mapa zapełnia się w miarę odkrywania świata.

## Features / Funkcje

- Herbs, ore and chests recorded when you gather them; quest objects are ignored
- **Window** (`/gt`, minimap button, Esc → Options → AddOns): statistics per resource and zone, all settings without commands
- **Icon styles per type**: resource icon, type icon, frameless, small dot or map symbol – plus a visibility slider for pins that blend into the map
- Tooltip: times gathered, first/last discovery, total loot, which of your characters found it
- Zone pins are also shown on the continent map
- Shift + right-click a pin to delete it
- Polish and English

## Installation / Instalacja

Copy the `Groundtruth` folder (and the small `Odkrywca` helper, if you used Odkrywca before) to:

```
World of Warcraft\_forever_\Interface\AddOns\
```

Old Odkrywca discoveries are imported automatically on first login. / Stare odkrycia z Odkrywcy przechodzą automatycznie przy pierwszym logowaniu.

## Commands / Komendy

| English | Polski | |
|---|---|---|
| `/gt` | `/gt` | window / okno |
| `/gt show` | `/gt pokaz` | toggle pins / pinezki |
| `/gt herbs` · `ore` · `chests` | `/gt ziola` · `rudy` · `skrzynie` | filters / filtry |
| `/gt mine` | `/gt moje` | this character only / tylko ta postać |
| `/gt size 18` | `/gt rozmiar 18` | icon size / rozmiar ikon |
| `/gt stats` | `/gt stat` | summary / podsumowanie |
| `/gt clear yes` | `/gt wyczysc tak` | clear zone / wyczyść strefę |
| `/gt reset yes` | `/gt reset tak` | delete all / usuń wszystko |
| `/gt lang pl` | `/gt jezyk en` | language / język |

`/odk` still works. / `/odk` nadal działa.

## License

MIT
