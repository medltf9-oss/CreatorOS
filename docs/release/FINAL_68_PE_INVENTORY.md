# Final 68-PE inventory - CreatorOS v1.0.0

**Status:** BASELINE, NOT A RELEASE CANDIDATE. The machine-readable companion is
`FINAL_68_PE_INVENTORY.json`. It reconciles the accepted unsigned 0.8.0 installer because no signed
v1.0.0 installer exists. Regenerate with `audit-installer-pes.ps1 -RequireReleaseReady` after signing.

Counts: 68 PEs, 44 valid vendor signatures, 24 unsigned, 3 first-party, 21 vendor-allowed unsigned,
0 policy failures. The three first-party images must become valid, timestamped and exact-publisher
before release.

---
# A08 complete installer-inclusive PE inventory

Generated: 2026-11-27T15:15:26.9593274Z
Installer: CreatorOS-Setup-0.8.0.exe
Installer SHA-256: a45ffb1e4e499a9c1ae055232774d339e8fe109f52717cf5b42befa7c66d7352
Expected publisher: not specified on the unsigned baseline; the signed candidate must name the exact CA-issued subject.

PE files: 68 (signed Valid: 44, unsigned: 24, first-party: 3, allowed unsigned vendor: 21)

| # | Path | Scope | Signature | Policy | Signer |
|---|------|-------|-----------|--------|--------|
| 1 | $PLUGINSDIR/nsDialogs.dll | nsis-plugin | NotSigned | allowed-unsigned-vendor |  |
| 2 | $PLUGINSDIR/nsExec.dll | nsis-plugin | NotSigned | allowed-unsigned-vendor |  |
| 3 | $PLUGINSDIR/nsis7z.dll | nsis-plugin | NotSigned | allowed-unsigned-vendor |  |
| 4 | $PLUGINSDIR/StdUtils.dll | nsis-plugin | NotSigned | allowed-unsigned-vendor |  |
| 5 | $PLUGINSDIR/System.dll | nsis-plugin | NotSigned | allowed-unsigned-vendor |  |
| 6 | $PLUGINSDIR/UAC.dll | nsis-plugin | NotSigned | allowed-unsigned-vendor |  |
| 7 | $PLUGINSDIR/WinShell.dll | nsis-plugin | NotSigned | allowed-unsigned-vendor |  |
| 8 | $R0/Uninstall CreatorOS.exe | uninstaller | NotSigned | first-party-unsigned |  |
| 9 | app/CreatorOS.exe | application | NotSigned | first-party-unsigned |  |
| 10 | app/d3dcompiler_47.dll | application | Valid | vendor-signed | CN=Microsoft Windows, O=Microsoft Corporation, L=Redmond, S=Washington, C=US |
| 11 | app/dxcompiler.dll | application | NotSigned | allowed-unsigned-vendor |  |
| 12 | app/electron_wer.dll | application | NotSigned | allowed-unsigned-vendor |  |
| 13 | app/ffmpeg.dll | application | NotSigned | allowed-unsigned-vendor |  |
| 14 | app/resources/backend/DLLs/_asyncio.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 15 | app/resources/backend/DLLs/_bz2.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 16 | app/resources/backend/DLLs/_ctypes.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 17 | app/resources/backend/DLLs/_ctypes_test.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 18 | app/resources/backend/DLLs/_decimal.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 19 | app/resources/backend/DLLs/_elementtree.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 20 | app/resources/backend/DLLs/_hashlib.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 21 | app/resources/backend/DLLs/_lzma.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 22 | app/resources/backend/DLLs/_msi.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 23 | app/resources/backend/DLLs/_multiprocessing.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 24 | app/resources/backend/DLLs/_overlapped.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 25 | app/resources/backend/DLLs/_queue.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 26 | app/resources/backend/DLLs/_socket.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 27 | app/resources/backend/DLLs/_sqlite3.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 28 | app/resources/backend/DLLs/_ssl.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 29 | app/resources/backend/DLLs/_testbuffer.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 30 | app/resources/backend/DLLs/_testcapi.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 31 | app/resources/backend/DLLs/_testclinic.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 32 | app/resources/backend/DLLs/_testconsole.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 33 | app/resources/backend/DLLs/_testimportmultiple.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 34 | app/resources/backend/DLLs/_testinternalcapi.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 35 | app/resources/backend/DLLs/_testmultiphase.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 36 | app/resources/backend/DLLs/_testsinglephase.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 37 | app/resources/backend/DLLs/_tkinter.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 38 | app/resources/backend/DLLs/_uuid.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 39 | app/resources/backend/DLLs/_wmi.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 40 | app/resources/backend/DLLs/_zoneinfo.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 41 | app/resources/backend/DLLs/libcrypto-3.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 42 | app/resources/backend/DLLs/libffi-8.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 43 | app/resources/backend/DLLs/libssl-3.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 44 | app/resources/backend/DLLs/pyexpat.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 45 | app/resources/backend/DLLs/select.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 46 | app/resources/backend/DLLs/sqlite3.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 47 | app/resources/backend/DLLs/tcl86t.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 48 | app/resources/backend/DLLs/tk86t.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 49 | app/resources/backend/DLLs/unicodedata.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 50 | app/resources/backend/DLLs/winsound.pyd | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 51 | app/resources/backend/DLLs/zlib1.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 52 | app/resources/backend/Lib/site-packages/httptools/parser/parser.cp312-win_amd64.pyd | application | NotSigned | allowed-unsigned-vendor |  |
| 53 | app/resources/backend/Lib/site-packages/httptools/parser/url_parser.cp312-win_amd64.pyd | application | NotSigned | allowed-unsigned-vendor |  |
| 54 | app/resources/backend/Lib/site-packages/markupsafe/_speedups.cp312-win_amd64.pyd | application | NotSigned | allowed-unsigned-vendor |  |
| 55 | app/resources/backend/Lib/site-packages/psutil/_psutil_windows.pyd | application | NotSigned | allowed-unsigned-vendor |  |
| 56 | app/resources/backend/Lib/site-packages/pydantic_core/_pydantic_core.cp312-win_amd64.pyd | application | NotSigned | allowed-unsigned-vendor |  |
| 57 | app/resources/backend/Lib/site-packages/watchfiles/_rust_notify.pyd | application | NotSigned | allowed-unsigned-vendor |  |
| 58 | app/resources/backend/Lib/site-packages/websockets/speedups.cp312-win_amd64.pyd | application | NotSigned | allowed-unsigned-vendor |  |
| 59 | app/resources/backend/Lib/site-packages/yaml/_yaml.cp312-win_amd64.pyd | application | NotSigned | allowed-unsigned-vendor |  |
| 60 | app/resources/backend/python.exe | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 61 | app/resources/backend/python3.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 62 | app/resources/backend/python312.dll | application | Valid | vendor-signed | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US |
| 63 | app/resources/backend/vcruntime140.dll | application | Valid | vendor-signed | CN=Microsoft Windows Software Compatibility Publisher, O=Microsoft Corporation, L=Redmond, S=Washington, C=US |
| 64 | app/resources/backend/vcruntime140_1.dll | application | Valid | vendor-signed | CN=Microsoft Windows Software Compatibility Publisher, O=Microsoft Corporation, L=Redmond, S=Washington, C=US |
| 65 | app/resources/elevate.exe | application | NotSigned | allowed-unsigned-vendor |  |
| 66 | app/vk_swiftshader.dll | application | NotSigned | allowed-unsigned-vendor |  |
| 67 | app/vulkan-1.dll | application | NotSigned | allowed-unsigned-vendor |  |
| 68 | installer | outer-installer | NotSigned | first-party-unsigned |  |
