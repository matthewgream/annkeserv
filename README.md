# annkeserv

One of four tools for a house's Annke cameras: three keep an archive of their clips, each working on what the one before
left, and one drives the cameras themselves:

| | |
|---|---|
| [annkepull](https://github.com/matthewgream/annkepull) | fetches the event clips from the cameras' SD cards into the archive, every 2 hours by day, 4 by night |
| [annkescan](https://github.com/matthewgream/annkescan) | flags the people, animals and vehicles in each clip, with reports to MQTT; and vehicles and people at the wide camera, as its stills come, with what is looked for at each camera switched over MQTT; and, once they are old, removes the clips with nothing in them (annkeprune) |
| **annkeserv** | browses the archive over HTTP, with what annkescan found |
| [annkemqtt](https://github.com/matthewgream/annkemqtt) | the cameras over MQTT, and back: their alarm (a siren, spoken warnings, a prompt tone) sounded, their white light on for a while, and a recording to their cards, on request, for the house console; and keeps each camera's settings, a snapshot when they change (annkeconf) |

The archive's three share nothing but its files (`<archive>/<camera>/<YYYYMMDD>/recording_<...>.mp4`, with annkescan's
`.json` and `.jpg` beside each clip), and annkemqtt nothing but the cameras, so each runs on its own.

Browses the camera archive over HTTP, for the house: a selector of cameras at the top, a calendar of
the days each camera has (newest first), and per day the day's clips in time order with their
length and size. The public wide view stays on the weather archiver (port 80); this one is internal.

Pages follow the weather archiver's snapshot pages (`/opt/weather/server/http`) in look and layout,
without its dependencies: plain `node:http`, no npm packages.

| | |
|---|---|
| `annkeserv` | the server (Node, no npm deps) |
| `annkeserv-storage.service` | gate: it needs `opt-storage-disk.mount` |

## Install

```sh
make test         # run it in the foreground from here, on the configured port
make install      # server, config, storage gate, service
make status       # service state, last log lines
```

Config goes to `/etc/default/annkeserv` (mode 600: it holds the password). A per-host
`annkeserv.<hostname>.cfg` is used instead of `annkeserv.cfg` when present.

## Layout

    /                           -> /<first camera>/list
    /<camera>/list              calendar of the camera's days
    /<camera>/list/<YYYYMMDD>   the day's clips (and detections), oldest first
    /<camera>/file/<file>       a file, served with byte ranges (video seeks)
    /admin                      asks for the admin's login

Each `camera-<name>=<directory>` is one of two shapes, told apart by what is in it:

- day subdirectories, `<YYYYMMDD>/recording_<YYYYMMDDHHMMSS>.mp4` (as annkepull writes);
- top-level files with the date in the name, `timelapse_<YYYYMMDD>.mp4`.

Either way a day links to its day page, even when it has just the one file.

Clip lengths are read from each mp4's movie header and remembered while the file is unchanged. The
header is near the start when the file is written with `+faststart`, as annkepull does, and otherwise
after the media, as in the timelapse.

## What was seen

annkescan writes beside each clip what it saw (`recording_<...>.json`, `{"seen": {"people": 0.85, ...}}`)
and, when it saw something, a thumbnail with the detections boxed (`.jpg`). annkeserv shows them without
adding weight to the pages:

- a day's page marks a clip with 🚶 people, 🐾 animals, 🚗 vehicles; hovering the icons shows the
  thumbnail (loaded only then), and on a phone tapping them opens it; the header counts the clips with
  each, and how many have been checked so far;
- the calendar shows days with anything seen in orange, and hovering any day gives a card with its clip
  count and what was seen.
- under a day's title, side by side, the days either side that have something (the later first, as in the
  calendar), also by the arrow keys.

A day's results are read once per change of its directory (annkescan renames its files into place,
which updates the directory's mtime), and all of them once at startup, in the background, so the
calendar does not wait on hundreds of small reads.

Login is HTTP basic: any username, the configured password. An empty `password=` turns the login off.

## Detections

A camera can also have detections, set with `detections-<name>=<directory>`. These are the stills that
annkescan-realtime found a vehicle in, kept with the boxes drawn as `<YYYYMMDD>/<YYYYMMDDHHMMSS>.jpg`,
in UTC, and those with people or animals, as `<YYYYMMDDHHMMSS>-people.jpg` and `-animals.jpg`. On workshop, the wide camera's are in
`/opt/storage/weather/detections`.

They are shown by local time:

- the calendar shows days with any in orange, and hovering one gives a card with how many there were
  and from when to when;
- a day's page lists each detection among the day's files, with its time, its size and "View Image";
  hovering the 🚗 (or 🚶, or 🐾) shows the still.

A UTC day's directory is re-read only when it has changed.

## Screening

What is found is sometimes wrong, and often in the same place again. With `screens=<directory>`, annkescan's folder of
known false positives, the user `admin` (the same password; `admin=` for another name) can say so. Go to `/admin` to be
asked for that login, as a browser keeps the one it has. A day's page then has, after each clip and still, each thing
found, with its score and two buttons; over one, the picture is shown with that one marked:

- **screen**: whatever of its kind (people, animals, vehicles) is found in that place, at about that size, is left out, in
  what was found before and from now on. It first says how many others that is.
- **remove**: that one alone is left out, in that clip or still. For where something real may well come.

With `screens-below-<camera>=<score>` (wide: 0.7), a screen made for that camera leaves out only those scoring less (or
less than a little over its own), so something clear in that place still counts. annkescan-realtime's own rules for wide's
animals show on the admin's pages too, as **too big** and **too low here** (in an area that needs a higher score), without
undo: they are its config's.

What was left out stays on the admin's pages, in grey, with **undo**. Nobody else sees it, and it is not counted. The list
hides it too, until "hide ... removed/screened", at its top right, is unticked; the browser tab keeps that from day to day.

With `kept=<directory>`, the admin can mark a clip or a still to keep: the star beside it (orange when kept), a file
`<camera>-<name>.json` there. annkeprune never removes a clip marked so, and a **kept** tab lists them all, each with
its star, to take it off from there (its line stays, in grey, until the page is loaded again). With
`tuning=<file>`, the tuning log (annkescan's `TUNING.md`) is shown at the end of the help page.

The admin also has a **help** tab beside the cameras, which says all this, with the settings as they are (with
`annkescan=<its config>`, annkescan's too: what it looks for where, and its rules).

Each is one small file in that folder, `web-<...>.json`, which undo deletes. annkescan (clips) and annkescan-realtime
(wide's stills) go by them within seconds: they correct the results already written, and their pictures. The pages here go
by them at once. The service can write nothing but that folder (`annkeserv.service.d/screens.conf`, which `make install`
writes from the config), and only takes these requests as JSON from its own pages, so no other site can send them with the
browser's login.

## License

CC BY-NC-SA 4.0 — see [LICENSE](LICENSE).
