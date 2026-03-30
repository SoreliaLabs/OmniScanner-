# OmniScanner 📄🚀

A high-performance, professional-grade Document Scanner and PDF Converter application built entirely with **Flutter**. OmniScanner leverages native device capabilities to provide real-time edge detection, offline text recognition (OCR), image processing, and memory-safe PDF generation.

![Flutter](https://img.shields.io/badge/Flutter-%2302569B.svg?style=for-the-badge&logo=Flutter&logoColor=white)
![Dart](https://img.shields.io/badge/dart-%230175C2.svg?style=for-the-badge&logo=dart&logoColor=white)
![Riverpod](https://img.shields.io/badge/riverpod-%231A237E.svg?style=for-the-badge&logo=dart&logoColor=white)

## ✨ Core Features

*   📸 **Smart Camera Capture:** Real-time document edge detection and perspective correction using Google ML Kit.
*   🎨 **Image Processing Engine:** Apply custom filters (B&W, Greyscale, Enhance), rotate, duplicate, and manually adjust 4-corner crop nodes.
*   🔤 **Offline OCR (Text Recognition):** Extract text from any scanned document directly on the device without internet access.
*   📑 **OOM-Safe PDF Conversion:** Convert dozens of high-resolution camera images into encrypted PDFs seamlessly using Dart Isolates, avoiding "Out of Memory" crashes.
*   🗂️ **Local Document Manager:** Organized dashboard with drag-and-drop page reordering, sort/search functionalities, and grid/list toggles stored efficiently via Hive.
*   📤 **Export & Share:** Native OS sharing (WhatsApp, Email) and built-in PDF Viewer.

## 🛠️ Architecture & Tech Stack

The application is built using a feature-first modular architecture focusing on clean separation of concerns and memory efficiency.

*   **Framework:** Flutter (Targeting Android & iOS)
*   **State Management:** Riverpod 2.0 (`flutter_riverpod`)
*   **Local Storage/Database:** Hive (Manual Type Adapters for performance)
*   **Machine Learning:** `google_mlkit_document_scanner`, `google_mlkit_text_recognition`
*   **Image Processing:** `image` (Pure Dart), `photo_manager`
*   **PDF Generation & Viewing:** `pdf`, `printing`, `syncfusion_flutter_pdfviewer`
*   **Routing:** `go_router` (ShellRoutes for persistent bottom navigation)

## 🚀 Getting Started

### Prerequisites
*   Flutter SDK (>= 3.0.0)
*   A physical Android or iOS device (Highly recommended over emulators due to native camera and ML Kit constraints).

### Installation

1. Clone the repository:
   ```bash
   git clone https://github.com/yourusername/OmniScanner.git
   ```
2. Navigate into the project folder:
   ```bash
   cd OmniScanner/omniscanner
   ```
3. Get the Flutter dependencies:
   ```bash
   flutter pub get
   ```
4. Run the application:
   ```bash
   flutter run
   ```

## 🔒 Permissions Required
To function correctly, OmniScanner will request the following permissions at runtime:
- **Camera:** Required for document scanning.
- **Storage/Photo Library:** Required for importing existing images and saving generated PDFs.

## 🤝 Contributing
Contributions, issues, and feature requests are welcome! Feel free to check the [issues page](https://github.com/yourusername/OmniScanner/issues).

## 📄 License
This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
