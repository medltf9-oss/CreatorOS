# Signing target audit - CreatorOS 0.8.0

Generated: 2026-11-27T12:45:36.3866986Z

Release directory: `D:\CreatorOS\releases\0.8.0`

| Metric | Value |
| --- | ---: |
| PE files | 60 |
| Must-sign targets | 2 |
| Must-sign failures | 2 |
| Vendor-signature failures | 0 |
| Review-required files | 0 |
| Release ready | False |

| Path | Category | Policy | Sig status | Timestamp | Signer | SHA-256 |
| --- | --- | --- | --- | --- | --- | --- |
| `win-unpacked\CreatorOS.exe` | app-shell | must-sign | NotSigned | False | (none) | `a547b53fbee4dd4a...` |
| `win-unpacked\d3dcompiler_47.dll` | electron-vendor | keep-vendor | Valid | True | CN=Microsoft Windows, O=Microsoft Corporation, L=Redmond, S=Washington, C=US | `f5c95e919b4ffa1a...` |
| `win-unpacked\dxcompiler.dll` | electron-vendor | keep-unsigned-pinned | NotSigned | False | (none) | `fa1a0580c59a4e23...` |
| `win-unpacked\electron_wer.dll` | electron-vendor | keep-unsigned-pinned | NotSigned | False | (none) | `8227993394c24499...` |
| `win-unpacked\ffmpeg.dll` | electron-vendor | keep-unsigned-pinned | NotSigned | False | (none) | `f77b7b9c72918432...` |
| `win-unpacked\vk_swiftshader.dll` | electron-vendor | keep-unsigned-pinned | NotSigned | False | (none) | `38cf8048da8182a9...` |
| `win-unpacked\vulkan-1.dll` | electron-vendor | keep-unsigned-pinned | NotSigned | False | (none) | `a31bd7ed53eb08eb...` |
| `CreatorOS-Setup-0.8.0.exe` | installer | must-sign | NotSigned | False | (none) | `a45ffb1e4e499a9c...` |
| `win-unpacked\resources\elevate.exe` | installer-helper | keep-unsigned-pinned | NotSigned | False | (none) | `9b1fbf0c11c520ae...` |
| `win-unpacked\resources\backend\Lib\site-packages\httptools\parser\parser.cp312-win_amd64.pyd` | python-extension | keep-unsigned-pinned | NotSigned | False | (none) | `47896a50d43f9504...` |
| `win-unpacked\resources\backend\Lib\site-packages\httptools\parser\url_parser.cp312-win_amd64.pyd` | python-extension | keep-unsigned-pinned | NotSigned | False | (none) | `9facd161bf0d3e3b...` |
| `win-unpacked\resources\backend\Lib\site-packages\markupsafe\_speedups.cp312-win_amd64.pyd` | python-extension | keep-unsigned-pinned | NotSigned | False | (none) | `a1bf1fb566f920b5...` |
| `win-unpacked\resources\backend\Lib\site-packages\psutil\_psutil_windows.pyd` | python-extension | keep-unsigned-pinned | NotSigned | False | (none) | `0035450801bd7d93...` |
| `win-unpacked\resources\backend\Lib\site-packages\pydantic_core\_pydantic_core.cp312-win_amd64.pyd` | python-extension | keep-unsigned-pinned | NotSigned | False | (none) | `4e5d4f530f6b4531...` |
| `win-unpacked\resources\backend\Lib\site-packages\watchfiles\_rust_notify.pyd` | python-extension | keep-unsigned-pinned | NotSigned | False | (none) | `ab938b663eb2ee62...` |
| `win-unpacked\resources\backend\Lib\site-packages\websockets\speedups.cp312-win_amd64.pyd` | python-extension | keep-unsigned-pinned | NotSigned | False | (none) | `3529146aa3008abc...` |
| `win-unpacked\resources\backend\Lib\site-packages\yaml\_yaml.cp312-win_amd64.pyd` | python-extension | keep-unsigned-pinned | NotSigned | False | (none) | `277465fd0529f2ed...` |
| `win-unpacked\resources\backend\DLLs\_asyncio.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `c77de90cad749087...` |
| `win-unpacked\resources\backend\DLLs\_bz2.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `65f610646d10d5ba...` |
| `win-unpacked\resources\backend\DLLs\_ctypes.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `0e56107a89110053...` |
| `win-unpacked\resources\backend\DLLs\_ctypes_test.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `dceb02afc2055f55...` |
| `win-unpacked\resources\backend\DLLs\_decimal.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `aeacfead2befcc07...` |
| `win-unpacked\resources\backend\DLLs\_elementtree.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `5009a9a53c03ef83...` |
| `win-unpacked\resources\backend\DLLs\_hashlib.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `03d233dbace59916...` |
| `win-unpacked\resources\backend\DLLs\_lzma.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `e3deecc1f59a3b81...` |
| `win-unpacked\resources\backend\DLLs\_msi.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `b49332bae154ebdd...` |
| `win-unpacked\resources\backend\DLLs\_multiprocessing.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `2c636df7059cb0dd...` |
| `win-unpacked\resources\backend\DLLs\_overlapped.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `662126ff80c3a1b4...` |
| `win-unpacked\resources\backend\DLLs\_queue.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `48e76e0ad63f6932...` |
| `win-unpacked\resources\backend\DLLs\_socket.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `3efa4636cf9e3508...` |
| `win-unpacked\resources\backend\DLLs\_sqlite3.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `64b51df2805c58b0...` |
| `win-unpacked\resources\backend\DLLs\_ssl.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `0bc527d2dbc50009...` |
| `win-unpacked\resources\backend\DLLs\_testbuffer.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `282730e6d724b1bb...` |
| `win-unpacked\resources\backend\DLLs\_testcapi.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `a9ef0d24868b88ef...` |
| `win-unpacked\resources\backend\DLLs\_testclinic.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `fe057479c5a0725c...` |
| `win-unpacked\resources\backend\DLLs\_testconsole.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `f594bd798abf4f1f...` |
| `win-unpacked\resources\backend\DLLs\_testimportmultiple.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `8fbd69ecd8ad56e6...` |
| `win-unpacked\resources\backend\DLLs\_testinternalcapi.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `1e81a0f036d8c653...` |
| `win-unpacked\resources\backend\DLLs\_testmultiphase.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `69c8896d1a21b0d8...` |
| `win-unpacked\resources\backend\DLLs\_testsinglephase.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `65ade81cba80c618...` |
| `win-unpacked\resources\backend\DLLs\_tkinter.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `ed2f7b2c9984032c...` |
| `win-unpacked\resources\backend\DLLs\_uuid.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `acce4f281d7ffb2d...` |
| `win-unpacked\resources\backend\DLLs\_wmi.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `a980f1e7a29842bd...` |
| `win-unpacked\resources\backend\DLLs\_zoneinfo.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `76f1439cda82ab69...` |
| `win-unpacked\resources\backend\DLLs\libcrypto-3.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `ccfffddcd3defb8d...` |
| `win-unpacked\resources\backend\DLLs\libffi-8.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `eff52743773eb550...` |
| `win-unpacked\resources\backend\DLLs\libssl-3.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `007142039f04d04e...` |
| `win-unpacked\resources\backend\DLLs\pyexpat.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `d615e193d1affcdb...` |
| `win-unpacked\resources\backend\DLLs\select.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `d4d7181b11db0bd2...` |
| `win-unpacked\resources\backend\DLLs\sqlite3.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `8daa45684bf6688f...` |
| `win-unpacked\resources\backend\DLLs\tcl86t.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `b894e0c9a7d2b56f...` |
| `win-unpacked\resources\backend\DLLs\tk86t.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `3883976d6270c44c...` |
| `win-unpacked\resources\backend\DLLs\unicodedata.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `208ee1cd3cbad082...` |
| `win-unpacked\resources\backend\DLLs\winsound.pyd` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `100e8d676777603c...` |
| `win-unpacked\resources\backend\DLLs\zlib1.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `a3a9487dd7a27be0...` |
| `win-unpacked\resources\backend\python.exe` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `4d6f5f81a4bca111...` |
| `win-unpacked\resources\backend\python3.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `fb975a606e7fbf74...` |
| `win-unpacked\resources\backend\python312.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Python Software Foundation, O=Python Software Foundation, L=Beaverton, S=Oregon, C=US | `9a0e3435aaa680d8...` |
| `win-unpacked\resources\backend\vcruntime140.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Microsoft Windows Software Compatibility Publisher, O=Microsoft Corporation, L=Redmond, S=Washington, C=US | `052ad6a20d375957...` |
| `win-unpacked\resources\backend\vcruntime140_1.dll` | runtime-vendor | keep-vendor | Valid | True | CN=Microsoft Windows Software Compatibility Publisher, O=Microsoft Corporation, L=Redmond, S=Washington, C=US | `6a99bc0128e0c7d6...` |

## Required signing targets

- **FAIL** `win-unpacked\CreatorOS.exe` - NotSigned, timestamped=False
- **FAIL** `CreatorOS-Setup-0.8.0.exe` - NotSigned, timestamped=False

## Review items

None.

This audit does not prove Smart App Control or SmartScreen acceptance. That requires a signed artifact on a clean SAC-enforced machine.
