# 💳 Personal Finance & Expense Tracker (Flutter Capstone Project)

A modern cross-platform mobile application for tracking personal finance, cards, and daily expenses. Built with Flutter & Dart as part of the Mobile Engineering Capstone Project.

---

## 📱 Features & Milestone 1 Deliverables
- **User Authentication & Form Validation**: Registration & Login screens with strict form validation using `GlobalKey<FormState>` and custom inputs.
- **Main Feed & Dashboard**: Responsive layout with balance overview, category filter chips (`ChoiceChip`), and dynamic transaction feeds.
- **Card Detail View**: Stack-overlay card banner, active/frozen status toggles, card perks with `Wrap` & `Chip` layout, and bottom sticky actions.
- **Zero RenderFlex Overflow**: Fully responsive design across different mobile screen sizes.

---

## 🛠 Tech Stack & Architecture
- **Framework**: Flutter SDK (Material 3 UI)
- **Language**: Dart (Sound Null Safety)
- **State Management**: `StatefulWidget` & `setState()`
- **Project Structure**:
  ```text
  lib/
  ├── main.dart
  ├── screens/
  │   ├── login_screen.dart
  │   ├── registration_screen.dart
  │   ├── main_feed_screen.dart
  │   └── detail_screen.dart
  └── widgets/
      ├── balance_card.dart
      └── transaction_card.dart
