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

## Release

`packaging/release-appimage.sh` builds `dist/blood-rip-VERSION-x86_64.AppImage` and its SHA-256 checksum from the
current commit; uncommitted changes are left out. Unless the commit has the tag `vVERSION`, its hash is part of
the file name. The version is `VERSION` in `rip/rip.blood`. The script publishes nothing. For a release:

```sh
git tag v0.1.0 && packaging/release-appimage.sh
git push origin v0.1.0 && gh release create v0.1.0 dist/blood-rip-0.1.0-x86_64.AppImage*
```

The AppImage is the window and the command line in one file. The system it runs on has to provide ffmpeg, the
encoders and tools, a Vulkan driver, Wayland and XCB client libraries, xkbcommon, Fontconfig, FreeType, HarfBuzz, and
a glibc at least as new as the script says at the end.

## Use

`build/blood-rip` opens the window, and `build/blood-rip help` lists the commands. For example:

```sh
build/blood-rip encode film.mkv --encoder x265 --args "--preset slow --crf 20" --audio Opus --yes
```

`ffmpeg`, `ffprobe` and `bash` are required. Encoders, `mkvmerge`, `MP4Box` and the others are used when
they are installed; Settings, Programs shows what was found. Settings are in `~/.config/blood-rip`.

*Nvidia NVENC*, *Intel Quick Sync*, *AMD and Intel VAAPI* and *AMD AMF* encode H.264, H.265 and AV1 on the graphics
card with nothing but its driver and ffmpeg. NVEncC, QSVEncC and VCEEncC are
[separate programs](https://github.com/rigaya/NVEnc) with more options (NVEncC is `nvenc` in the AUR).

NVEncC's colour space conversion, HDR to SDR conversion and some of its scalers also need `libnvrtc.so` and
the NPP libraries, which come with NVIDIA's CUDA toolkit and not with the driver.

## Presets

*Save as Preset…* on the overview keeps the encoder, format, filters, size, audio and project options under a name. Choosing
a preset for an open video leaves its crop, cuts, tracks and names alone. Presets are deleted in Settings, Project
Options, and are files in `~/.config/blood-rip/templates`. On the command line: `encode film.mkv --preset "My Preset"`.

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
`$BLOOD_RIP`. Scripts, and the events *After Source Opened*, *Before Job Adding*, *Before Job Processed* and
*Before Processing*, can change the project with its commands. Later events can only read it, and
*After Jobs Processed* and *Application Exit* have no saved project:

```sh
"$BLOOD_RIP" do "$BLOOD_RIP_PROJECT" get source_height
"$BLOOD_RIP" do "$BLOOD_RIP_PROJECT" set-filter Noise Light "hqdn3d=2:1:2:3"
```

`blood-rip commands` lists them all. Menu entries use the same commands; Tools, Edit Menu changes the menu.
StaxRip's PowerShell scripts use its .NET objects and have to be rewritten this way.

Macros such as `%source_file%` are quoted for the shell wherever they stand, except inside here-documents.
Projects can hold commands of their own (events don't come from projects, but the encoder, container and audio
type "Command Line" and custom switches do), so run projects from others only when you trust them.

## Not included

StaxRip's tool downloader and updater, its PowerShell host, its AviSynth+ and VapourSynth plugin packages, the
eac3to window, the script editor's syntax colours and a video player are not part of this program. Tools and
plugins come from your distribution.

## Layout

| Path | Holds |
|---|---|
| `rip/enc` | Encoder parameter tables, command lines, switch import |
| `rip` | Projects, scripts, audio, muxing, jobs, assistant, command line |
| `app` | The window. Slow work runs in child processes of the same program |
| `cli` | The command line without the window |
