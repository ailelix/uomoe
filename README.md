# uomoe

![uomoe icon](./assets/icon/icon.png)

An unofficial, third-party, open source utility app for The University of Manchester.

Integrates [Canvas](https://canvas.manchester.ac.uk/) and [UoM ResourceBooker](https://resourcebooker.manchester.ac.uk/)

## Disclaimer

uomoe is an independent, unofficial application and is **not** affiliated with, endorsed by, sponsored by, or maintained by the University of Manchester, Instructure (Canvas LMS) or Scientia (Resource Booker). All trademarks, names and logos belong to their respective owners.

Use it at your own risk and check important academic information through official University services. See the full disclaimer in the app.

## Quick Start
Go to release page, download the app for your platform and you are good to go

### Arch Linux

```sh
cd packaging/aur/uomoe-bin && makepkg -si
```

### Nix

```sh
nix run github:ailelix/uomoe
```

Both repackage the prebuilt Linux release, so the version follows the latest release they were bumped to.

## Development
Install [Flutter 3.50.1+](https://docs.flutter.dev/install/manual)

> On Linux, besides Flutter's own [Linux toolchain](https://docs.flutter.dev/platform-integration/linux/setup), you need WebKitGTK 4.1 (for the login window) and libsecret (for secure token storage)

## License

[MIT](LICENSE). The bundled Noto Sans font is licensed under the [SIL Open Font License 1.1](assets/fonts/NotoSans/OFL.txt).

The Resource Booker floor plans (`assets/floor_plans/`, generated from `tool/floor_plans/raw/`) are derived from the University of Manchester's indoor map data served by [MapsIndoors](https://www.mapspeople.com/mapsindoors/) (MapsPeople). This data belongs to its respective owners and is not covered by the MIT License.

This project draws conceptual inspiration from [Instructure's Canvas Android App Repo](https://github.com/instructure/canvas-android). However, it is an independent implementation, developed from scratch. No source code has been copied, adapted, or derived from the original project.

Also, special thanks to [SHUOSC](https://www.shuosc.org/) (Shanghai University Open Source Community) and [ShuYo](https://shuyo.work/) Project
