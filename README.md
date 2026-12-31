# Blood Rip

A rewrite of [StaxRip](https://github.com/staxrip/staxrip), the video encoding front end, in
[Blood](https://github.com/anomalyco/blood). It runs on Linux and has a window and a command line.

## Build

Needs Blood 0.0.26, Clang 19 or newer, a Vulkan driver, and the development packages for Wayland, XCB,
xkbcommon, FreeType, HarfBuzz and Fontconfig.

```sh
tools/setup.sh                                                        # once; fills .deps
BLOOD_CC="$PWD/tools/wgpu-clang" blood build app.main -o build/blood-rip   # window and command line
blood build cli.main -o build/blood-rip-cli                           # command line only, no GPU libraries
BLOOD_CC="$PWD/tools/wgpu-clang" blood test rip app
```

The window looks for `libwgpu_native.so` in this folder's `.deps`, so keep that folder where it is.

## Use

`build/blood-rip` opens the window, and `build/blood-rip help` lists the commands. For example:

```sh
build/blood-rip encode film.mkv --encoder x265 --args "--preset slow --crf 20" --audio Opus --yes
```

`ffmpeg`, `ffprobe` and `bash` are required. Encoders, `mkvmerge`, `MP4Box` and the others are used when
they are installed; the Tools page shows what was found. Settings are in `~/.config/blood-rip`.

NVEncC's colour space conversion, HDR to SDR conversion and some of its scalers also need `libnvrtc.so` and
the NPP libraries, which come with NVIDIA's CUDA toolkit and not with the driver.

## Filters

VapourSynth and AviSynth+ work as in StaxRip. FFmpeg filter graphs are the default, because they need
nothing but ffmpeg.

## Sources

Video files, Blu-ray folders and disc images (needs `7z`; copy-protected discs are not supported), several
files merged into one, and StaxRip's own `.srip` projects and templates. Files a `.srip` project names are
looked for beside the project.

## Scripts and events

Events run a command when something happens; scripts are files in `~/.config/blood-rip/scripts` and appear in
the Scripts menu. Both can use any language. They get the project in `$BLOOD_RIP_PROJECT` and the program in
`$BLOOD_RIP`, and change the project with its commands:

```sh
"$BLOOD_RIP" do "$BLOOD_RIP_PROJECT" get source_height
"$BLOOD_RIP" do "$BLOOD_RIP_PROJECT" set-filter Noise Light "hqdn3d=2:1:2:3"
```

`blood-rip commands` lists them all. Menu entries use the same commands; Tools, Edit Menu changes the menu.
StaxRip's PowerShell scripts use its .NET objects and have to be rewritten this way.

## Layout

| Path | Holds |
|---|---|
| `rip/enc` | Encoder parameter tables, command lines, switch import |
| `rip` | Projects, scripts, audio, muxing, jobs, assistant, command line |
| `app` | The window. Slow work runs in child processes of the same program |
| `cli` | The command line without the window |
