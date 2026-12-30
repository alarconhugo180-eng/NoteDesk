<p align="center">
  <img src="assets/notedesk.png" alt="NoteDesk notebook icon" width="104">
</p>

<h1 align="center">NoteDesk</h1>

<p align="center">
  An encrypted notebook for Windows.<br>
  Keep a note on your PC or send its encrypted text to PastyX.
</p>

<p align="center">
  <a href="https://github.com/alarconhugo180-eng/NoteDesk/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/alarconhugo180-eng/NoteDesk?color=5446da&amp;label=release"></a>
  <img alt="Windows x64" src="https://img.shields.io/badge/Windows-x64-2567c1">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-Dart-08766c">
  <a href="LICENSE"><img alt="MIT License" src="https://img.shields.io/badge/license-MIT-5446da"></a>
</p>

<p align="center">
  <strong><a href="https://github.com/alarconhugo180-eng/NoteDesk/releases/latest/download/NoteDesk-Setup.exe">Download for Windows</a></strong>
  &nbsp; · &nbsp;
  <a href="https://github.com/alarconhugo180-eng/NoteDesk/releases">Release notes</a>
  &nbsp; · &nbsp;
  <a href="#build-from-source">Build from source</a>
</p>

## Getting started

1. Run **NoteDesk-Setup.exe** on Windows x64. Choose whether to create a desktop shortcut. On the final screen, choose whether to launch NoteDesk.
2. Choose **PastyX** or **On this PC** in the top bar. Each mode has its own list.
3. Select **New note**, choose a name and enter a long, unique password. You only need to enter it once per editing session.
4. Write your note and press **Ctrl+S**. NoteDesk returns to **My notes** after confirming the save. If saving fails, your text stays in the editor.

> [!IMPORTANT]
> Keep a record of the name and password. There is no password reset. Avoid sensitive information in note names, which remain readable in both modes.

## Where notes live

| | On this PC | PastyX |
|---|---|---|
| Note body | Encrypted file on your computer | Encrypted on your PC before upload |
| Internet | Works offline | Required to open, save or delete |
| Local storage | `%LOCALAPPDATA%\NoteDesk\Notes` | Bookmarks in `%LOCALAPPDATA%\NoteDesk\PastyX` |
| Retention | Keep backups of the files | No expiry requested. Availability depends on the service |

Switching modes leaves your existing notes in place. NoteDesk never uploads local files automatically.

### Working with PastyX

- **New note** uses a public name of up to 60 lowercase letters or digits, with single hyphens between groups.
- **Add existing note** accepts a NoteDesk name or a PastyX link. **Open without adding** leaves the bookmark list unchanged.
- **Save** checks for remote changes before updating and reads the encrypted text back for verification. Two simultaneous writes can still conflict. Copy your edits before reopening a changed note.
- **Delete** asks for your password and removes the online note before removing its bookmark.

The PastyX website cannot decrypt NoteDesk text. Open these notes in NoteDesk. Ordinary PastyX pastes use a different format. See the [PastyX API documentation](https://pastyx.pages.dev/docs).

## Privacy and file formats

**Copy text** places the decrypted text on the Windows clipboard. Save your work before closing the application.

<details>
<summary>How NoteDesk protects note contents</summary>

### Local files

Each `.nd` file stores a name, list membership, a random 16-byte salt and an authenticated ciphertext. NoteDesk derives the AES-256-GCM key with PBKDF2-HMAC-SHA256 using 600,000 iterations. The note name is authenticated as additional data.

### PastyX format v1

NoteDesk hashes the UTF-8 password with SHA-512 and derives 64 bytes using PBKDF2-HMAC-SHA512 with 220,000 iterations. The salt is `NoteDesk/pastyx/v1/` followed by the public note ID. HMAC-SHA256 with distinct `NoteDesk/v1/` labels (`aes`, `view`, `edit`) produces three separate keys.

AES-256-GCM uses a fresh 12-byte nonce, a 16-byte authentication tag and the UTF-8 string `ND1:` followed by the note ID as associated data. The Base64 body contains the bytes `4E 44 01`, nonce, ciphertext and tag, in that order. The encoded size limit is 1,000,000 characters, about 750 KB of UTF-8 input.

PastyX receives the note name, ciphertext and separate Base64URL access tokens. The original password and AES key stay on your device. The read token travels in the HTTPS query and may appear in server logs. Keep backups of important notes.

</details>

## Build from source

Use Windows x64, Flutter with Dart 3.14.4 or later, Visual Studio with the **Desktop development with C++** workload and a Windows SDK. The installer build uses Inno Setup 7.

```powershell
flutter pub get
flutter analyze
flutter test -j 1
flutter build windows --release
& "$env:LOCALAPPDATA\Programs\Inno Setup 7\ISCC.exe" packaging\NoteDesk.iss
```

Adjust the compiler path if Inno Setup is installed elsewhere. The installer is written to the project root. Tests use temporary files and a simulated PastyX service without publishing any notes.

## License

NoteDesk is distributed under the [MIT License](LICENSE). Third-party components retain their respective licenses.
