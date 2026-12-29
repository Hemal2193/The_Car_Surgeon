<div align="center">

# The Car Surgeon

**Built for the people who keep the world moving.**

A cross-platform, offline-first garage management ERP built with Flutter.

![Flutter](https://img.shields.io/badge/Flutter-Framework-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-Language-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-Backend-3FCF8E?logo=supabase&logoColor=white)
![Hive](https://img.shields.io/badge/Hive-Local%20Database-FFB300)
![GetX](https://img.shields.io/badge/GetX-State%20Management-8E44AD)
![Windows](https://img.shields.io/badge/Windows-Supported-0078D4)
![Android](https://img.shields.io/badge/Android-Supported-3DDC84?logo=android&logoColor=white)

</div>

## Overview

**The Car Surgeon (TCS)** is a garage management application developed to simplify the everyday operations of a multibrand car and bike workshop. It brings customer records, vehicles, billing, quotations, payments and service reminders into a single workspace.

Built for real-world workshop use, TCS combines fast local storage with cloud synchronization, allowing users to continue working without an internet connection and synchronize their data across Windows and Android devices when connectivity is available.

## Features

### Dashboard & Universal Search
- Business overview with KPI cards and key operational metrics.
- Recent invoices, upcoming service reminders and quick payment actions.
- Universal search across business records.
- Interactive cards and direct navigation to relevant records.

### Customer Management
- Create, view, edit and delete customer records.
- Store primary and secondary contact numbers, email, address, GSTIN and PAN.
- View associated vehicles and invoice history from customer details.

### Vehicle Management
- Maintain vehicle records linked to customers.
- Store registration number, make, model, color, fuel type, chassis number and engine number.
- Access vehicle details and associated invoice history.

### Item & Service Management
- Maintain a reusable catalogue of products and services.
- Configure prices, GST rates and HSN/SAC codes.
- Select catalogue items during billing.

### Billing & GST Invoicing
- Create, edit and preview invoices using a shared billing workflow.
- Select customers, vehicles and line items.
- Record quantities, rates, taxes and discounts.
- Support individual item discounts and overall bill discounts.
- Record advance payments, due dates and outstanding balances.
- Maintain searchable invoice history with dedicated invoice numbering.

### Quotations
- Create and edit quotations using the existing invoice editor.
- Separate quotation IDs (`QUO-xxxx`) and invoice IDs (`INV-xxxx`).
- Switch between invoices and quotations within the Billing section.
- Preview, download and share quotation PDFs.
- Convert a quotation into an actual invoice using the invoice numbering workflow.
- Exclude quotations from payment collection and invoice payment reminders.

### PDF Generation & Preview
- Preview the generated A4 document before downloading or sharing.
- Generate branded tax invoices and quotations using a shared PDF layout.
- Include customer and vehicle information, itemized charges, discounts and totals.
- Display HSN/SAC summaries, CGST/SGST breakdowns and amounts in words.
- Include workshop information, bank details and signature area.
- Save and share generated PDF documents.

### Payments
- Collect payments against outstanding invoices.
- Search payable invoices using customer, vehicle or invoice information.
- Support full and partial payments, including advances.
- Record payment methods such as cash, UPI, card, bank transfer and cheque.
- Maintain payment history and track remaining balances.

### Service Reminders & WhatsApp
- Schedule upcoming vehicle services, engine oil changes and other follow-up visits.
- Associate reminders with customers, vehicles and relevant invoices.
- Display upcoming and overdue reminders on the dashboard.
- Track completed reminders.
- Send vehicle service and invoice payment reminders through WhatsApp.
- Share billing documents with customers.

### Offline-First & Multi-Device Sync
- Use Hive as the local source of data for the UI.
- Continue core business operations offline.
- Synchronize pending local changes with Supabase when online.
- Track record update timestamps, synchronization status and device identifiers.
- Propagate deletions through soft-delete records.
- Support synchronized workflows across Windows and Android.

## User Experience

| Windows Desktop | Android |
| --- | --- |
| Sidebar navigation | Mobile bottom navigation |
| Information-rich tables | Touch-friendly cards and tiles |
| Desktop-oriented document preview | Mobile-friendly document preview |
| Responsive billing editor | Responsive billing editor |
| Dashboard and payment workflows | Dashboard payment shortcuts |

Both platforms share business logic and data models, with layouts adapted to their respective screen sizes and interaction patterns.

## Technology Stack

| Technology | Purpose |
| --- | --- |
| Flutter | Cross-platform application framework |
| Dart | Application programming language |
| GetX | State management, dependency injection and navigation |
| Hive | Persistent local database |
| Supabase | Cloud backend and data synchronization |
| PostgreSQL | Remote relational database |
| `pdf` | PDF document generation |
| `printing` | PDF preview and document-related utilities |
| `file_selector` | Native file selection and save dialogs |

## Architecture

```mermaid
flowchart TD
    A[Windows UI] --> C[GetX Controllers]
    B[Android UI] --> C
    C --> D[(Hive Local Database)]
    D <--> E[Supabase Sync Service]
    E <--> F[(Supabase PostgreSQL)]
    C --> G[PDF Generation Service]
    G --> H[Preview / Download / Share]
```

The application follows a local-first approach: business data is stored locally, the UI reads from Hive, and the synchronization service exchanges changes with the cloud backend. This separates the user experience from network availability.

### Core Data Entities

| Entity | Responsibility |
| --- | --- |
| Customer | Customer identity and contact information |
| Vehicle | Vehicle information and customer association |
| Item | Reusable product and service catalogue |
| Invoice | Billing documents, including quotations distinguished by ID prefix |
| InvoiceItem | Line-item pricing, quantity and tax details |
| Payment | Invoice-linked payment transactions |
| Reminder | Scheduled follow-ups and completion status |

### Project Structure

The following is a high-level view of the application's organization (not an exhaustive file listing).

```text
lib/
├── controllers/     # Business logic and GetX state management
├── database/        # Hive boxes and document ID generation
├── models/          # Persistent business entities
├── screens/         # Dashboard, customers, vehicles, billing and other UI
├── services/        # PDF generation, caching and cloud synchronization
├── utils/           # Shared helpers and document-type utilities
├── widgets/         # Reusable UI components
└── main.dart        # Application entry point
```

## Typical Workshop Workflow

```mermaid
flowchart LR
    A[Customer & Vehicle] --> B[Quotation]
    B --> C[Invoice]
    A --> C
    C --> D[PDF / Share]
    C --> E[Collect Payment]
    C --> F[Schedule Service Reminder]
```

A workshop can prepare a quotation, share it with a customer, convert it into an invoice after approval, collect payments and schedule the next service visit without switching between separate applications.

## Getting Started

### Prerequisites

- Flutter SDK and Dart
- Android SDK for Android development
- Visual Studio with the Desktop development with C++ workload for Windows development
- A configured Supabase project for cloud synchronization

From the repository root:

```bash
flutter pub get
flutter doctor
```

Configure the Supabase connection using the project's existing configuration mechanism. Ensure the remote schema matches the application's models and synchronization logic. Never commit service-role keys, private credentials or real customer data.

### Run the application

```bash
# Windows
flutter run -d windows

# Android (with a connected device or emulator)
flutter devices
flutter run -d <device-id>
```

### Build release versions

```bash
flutter build windows --release
flutter build apk --release
```

<<<<<<< HEAD
## Screenshots

### Windows Desktop

| Dashboard | Billing & Quotations |
| :---: | :---: |
| ![Windows Dashboard](docs/screenshots/desktop_dashboard.jpg) | ![Windows Billing](docs/screenshots/desktop_billing.jpg) |

| Invoice PDF Preview | Payments |
| :---: | :---: |
| ![Windows Invoice PDF Preview](docs/screenshots/desktop_pdf_preview.jpg) | ![Windows Payments](docs/screenshots/desktop_payments.jpg) |

### Android Mobile

| Dashboard | Billing & Quotations |
| :---: | :---: |
| ![Android Dashboard](docs/screenshots/mobile_dashboard.jpg) | ![Android Billing](docs/screenshots/mobile_billing.jpg) |

| Invoice PDF Preview | Service Reminders |
| :---: | :---: |
| ![Android Invoice PDF Preview](docs/screenshots/mobile_pdf_preview.jpg) | ![Android Service Reminders](docs/screenshots/mobile_reminders.jpg) |
=======
>>>>>>> 98e2d789e9235cfdaea63fb9bc5dd561920b65c7

## Roadmap

- Google Sign-In using Supabase Auth and account-based data isolation.
- Additional reporting and business analytics.
- Local reminder notifications.
- Further backup, restore and synchronization improvements.

## Development

<<<<<<< HEAD
Developed by **Hemal Parmar** as an independently built Flutter application for real-world garage operations, with an emphasis on practical workflows, responsive design and offline-first architecture.
=======
Developed by **Hemal Parmar** as an independently built Flutter application for real-world garage operations with an emphasis on practical workflows, responsive design and offline-first architecture.
>>>>>>> 98e2d789e9235cfdaea63fb9bc5dd561920b65c7

---

<div align="center">

**The Car Surgeon** · Built with Flutter

</div>
