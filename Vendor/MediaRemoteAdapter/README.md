MediaRemoteAdapter v0.9.1
=========================

Source: https://github.com/ungive/mediaremote-adapter/tree/ca788dc4375c50433e64c7891a8002eda2018a3d

The include, src and bin directories are from upstream. See LICENSE for
redistribution terms. The project Makefile builds and signs the native
framework and copies the script and license into the application. Use
`make app` to package the player. A bare SwiftPM executable has no adapter.

The adapter uses the private macOS MediaRemote interface and system Perl.
Recheck streaming, artwork and transport commands after macOS upgrades.
