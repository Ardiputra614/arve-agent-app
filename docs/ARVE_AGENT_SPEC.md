# ARVE AGENT — Complete Product & Technical Specification

| | |
|---|---|
| **Project** | ARVE AGENT |
| **Version** | 1.0 |
| **Date** | 13 December 2026 |
| **Status** | Product & Technical Blueprint |
| **Mobile** | Flutter Android |
| **Web Dashboard** | React + TypeScript |
| **Backend** | Python |
| **Deployment Domain** | `agent.arvepos.com` |

---

## 1. Project Overview

### 1.1 What is ARVE AGENT?

ARVE AGENT adalah platform AI Business Automation yang dirancang untuk membantu pemilik bisnis menjalankan operasional perusahaan melalui satu sistem AI terpusat.

ARVE AGENT bukan sekadar chatbot. Sistem ini memiliki CEO Agent sebagai koordinator utama yang dapat menganalisis perintah, menyusun rencana, mendelegasikan pekerjaan kepada agent spesialis, menjalankan workflow, dan memberikan laporan hasil pekerjaan.

ARVE AGENT memiliki tiga komponen utama:

1. **Flutter Mobile App:** aplikasi Android untuk mengontrol perusahaan AI melalui smartphone.
2. **Web Dashboard:** panel administrasi untuk mengelola agent, task, workflow, integrasi, dan konfigurasi.
3. **Python Backend:** pusat orkestrasi AI, manajemen task, database, API, dan automation.

### 1.2 Product Vision

Membangun perusahaan AI yang mampu membantu mengelola:

- Manajemen bisnis.
- Marketing dan pembuatan konten.
- Riset pasar dan kompetitor.
- Customer service.
- Keuangan dan laporan.
- Operasional bisnis.
- Workflow automation.
- Analisis dan pengambilan keputusan.

### 1.3 Core Philosophy

- One Command.
- Multiple AI Workers.
- Real Business Execution.
- Human Controlled.
- Lightweight Infrastructure.
- Cost Efficient.

---

## 2. Product Objectives

### 2.1 Main Objectives

1. Pemilik bisnis dapat mengontrol pekerjaan AI dari smartphone.
2. CEO Agent mampu membagi pekerjaan kepada agent spesialis.
3. Setiap pekerjaan memiliki status dan riwayat.
4. AI dapat menjalankan automation sesuai izin.
5. Tindakan penting tetap membutuhkan persetujuan manusia.
6. Sistem dapat diintegrasikan dengan ARVEMART dan ARVEPoS.
7. Backend dapat berjalan dengan resource VPS terbatas.

### 2.2 MVP Features

- Authentication.
- CEO Agent Chat.
- Task Management.
- Agent Management.
- Approval Management.
- Automation Management.
- Usage Monitoring.
- AI Provider Settings.
- Notification.
- Web Dashboard.
- Flutter Android Application.

### 2.3 Non-Goals MVP

- Local LLM besar di VPS.
- Browser automation yang selalu berjalan.
- Kubernetes.
- Multi-tenant SaaS kompleks.
- Eksekusi pembayaran tanpa persetujuan.
- Akses terminal server tanpa pembatasan.

---

## 3. System Architecture

### 3.1 Architecture Overview

```
             FLUTTER ANDROID APP
                      |
              WEB DASHBOARD
                      |
                 HTTPS API
                      |
                    NGINX
                      |
              PYTHON BACKEND
                      |
        +-------------+-------------+
        |             |             |
     AUTH/RBAC      CEO AGENT     TASK ENGINE
        |             |             |
        |       ORCHESTRATOR        |
        |             |             |
        +-------------+-------------+
                      |
              AGENT REGISTRY
                      |
       +--------------+--------------+
       |              |              |
    MARKETING       RESEARCH       FINANCE
       |              |              |
       +--------------+--------------+
                      |
                 TOOL ENGINE
                      |
              APPROVAL GATE
                      |
              EXTERNAL SERVICES
                      |
                AI PROVIDERS
                      |
                  DATABASE
```

### 3.2 Backend Components

| Komponen | Fungsi |
|---|---|
| **Authentication** | Mengelola login, logout, session, password, dan hak akses. |
| **CEO Orchestrator** | Menerima instruksi pengguna, menganalisis kebutuhan, menyusun rencana, dan menentukan agent yang diperlukan. |
| **Agent Registry** | Menyimpan daftar agent, konfigurasi, status, dan kemampuan masing-masing. |
| **Task Engine** | Mengelola pekerjaan AI dari awal hingga selesai. |
| **Tool Engine** | Menyediakan fungsi yang dapat dipanggil oleh agent sesuai izin. |
| **Approval Engine** | Menghentikan tindakan berisiko sampai pengguna menyetujuinya. |
| **Workflow Engine** | Menjalankan pekerjaan otomatis berdasarkan trigger dan jadwal. |
| **Usage Manager** | Mengontrol token, biaya, dan batas penggunaan AI. |
| **Notification Engine** | Mengirim notifikasi status pekerjaan kepada pengguna. |
| **Audit Logger** | Mencatat aktivitas penting untuk keamanan dan pemeriksaan. |

---

## 4. Technology Stack

| Component | Technology |
|---|---|
| Backend | Python |
| API | Framework existing / FastAPI jika sesuai hasil audit |
| Mobile | Flutter |
| Web | React + TypeScript |
| Database MVP | SQLite |
| Database Scale | PostgreSQL |
| Reverse Proxy | Nginx |
| Streaming | Server-Sent Events |
| Push Notification | Firebase Cloud Messaging |
| AI Provider | OpenAI-compatible API |
| Deployment | Linux VPS |
| SSL | Let's Encrypt |

> **Important:** Pertahankan core ARVE AGENT yang sudah ada. Jangan melakukan rewrite total sebelum audit repository.

---

## 5. AI Company Structure

### 5.1 CEO Agent

CEO Agent adalah pusat koordinasi.

Tanggung jawab:

- Menerima perintah pengguna.
- Memahami tujuan bisnis.
- Membuat rencana kerja.
- Memilih agent yang sesuai.
- Membagi pekerjaan.
- Menggabungkan hasil.
- Meminta approval.
- Membuat laporan.

**Contoh:**

User: *"Analisis penjualan ARVEMART bulan ini dan buatkan strategi marketing."*

CEO Agent:

1. Memanggil Finance Agent.
2. Memanggil Research Agent jika dibutuhkan.
3. Memanggil Marketing Agent.
4. Menggabungkan hasil analisis.
5. Menyusun rekomendasi.
6. Menampilkan laporan kepada pengguna.

### 5.2 Specialist Agents

#### Marketing Agent
- Strategi marketing.
- Kalender konten.
- Copywriting.
- Ide promosi.
- Analisis kampanye.
- Rekomendasi peningkatan penjualan.

#### Research Agent
- Riset pasar.
- Analisis kompetitor.
- Riset produk.
- Pengumpulan informasi.
- Analisis tren.
- Pembuatan laporan.

#### Customer Service Agent
- Klasifikasi pertanyaan.
- Draft balasan pelanggan.
- FAQ.
- Analisis keluhan.
- Rekomendasi penyelesaian masalah.

#### Finance Agent
- Analisis pendapatan.
- Laporan pengeluaran.
- Ringkasan transaksi.
- Analisis keuntungan.
- Monitoring performa keuangan.

#### Operations Agent
- SOP bisnis.
- Checklist pekerjaan.
- Monitoring operasional.
- Evaluasi proses.
- Rekomendasi efisiensi.

#### Automation Agent
- Menjalankan workflow.
- Mengelola jadwal.
- Memantau trigger.
- Menjalankan task yang sudah diizinkan.

### 5.3 Agent Execution Rules

- Agent hanya aktif ketika dibutuhkan.
- Tidak semua agent berjalan bersamaan.
- Setiap agent memiliki batas token.
- Setiap agent memiliki batas tool call.
- Setiap agent memiliki timeout.
- Agent hanya dapat menggunakan tool yang diizinkan.
- Delegasi agent memiliki batas kedalaman.

---

## 6. Task Management

### 6.1 Task Lifecycle

```
PENDING
   |
PLANNING
   |
RUNNING
   |
REVIEW
   |
COMPLETED
```

Status tambahan:

- `APPROVAL_REQUIRED`
- `FAILED`
- `CANCELLED`

### 6.2 Task Features

- Membuat task dari chat.
- Melihat task aktif.
- Melihat task selesai.
- Melihat task gagal.
- Membatalkan task.
- Melihat progress.
- Melihat agent yang bekerja.
- Melihat hasil.
- Melihat riwayat aktivitas.
- Melihat penggunaan token.

### 6.3 Task Events

Setiap task memiliki event log:

- Task created.
- Planning started.
- Agent assigned.
- Tool executed.
- Approval requested.
- Approval accepted.
- Approval rejected.
- Task completed.
- Task failed.
- Task cancelled.

---

## 7. Approval System

Tidak semua tindakan boleh dilakukan secara otomatis.

### 7.1 Automatic Actions

Contoh tindakan yang dapat berjalan otomatis setelah dikonfigurasi:

- Membuat draft konten.
- Menganalisis laporan.
- Mengklasifikasi pesan.
- Mengumpulkan data.
- Membuat ringkasan.
- Menyusun rekomendasi.

### 7.2 Approval Required

Wajib mendapatkan persetujuan untuk:

- Mengirim pesan massal.
- Mempublikasikan konten.
- Menghapus data.
- Mengubah harga produk.
- Mengubah data produksi.
- Melakukan refund.
- Melakukan pembayaran.
- Mengubah konfigurasi keamanan.
- Mengubah credential.
- Melakukan production deployment.

### 7.3 Approval Interface

Setiap permintaan menampilkan:

- Nama tindakan.
- Agent yang meminta.
- Deskripsi pekerjaan.
- Target tindakan.
- Dampak tindakan.
- Waktu permintaan.
- Tombol **Approve**.
- Tombol **Reject**.

> Approval harus terikat pada payload tindakan yang disetujui. Jika payload berubah, sistem harus meminta approval baru.

---

## 8. Database Design

Database awal menggunakan SQLite untuk instalasi single-instance. PostgreSQL dapat digunakan ketika kebutuhan concurrency dan multi-user meningkat.

### 8.1 Tables

#### `users`
```
id
email
password_hash
display_name
role
is_active
created_at
updated_at
last_login_at
```

#### `sessions`
```
id
user_id
token_hash
expires_at
revoked_at
created_at
```

#### `conversations`
```
id
user_id
title
created_at
updated_at
```

#### `messages`
```
id
conversation_id
role
content
metadata_json
created_at
```

#### `agents`
```
id
name
description
enabled
config_json
created_at
updated_at
```

#### `tasks`
```
id
user_id
conversation_id
title
description
status
priority
result_json
error_code
created_at
started_at
finished_at
```

#### `task_events`
```
id
task_id
event_type
message
metadata_json
created_at
```

#### `approvals`
```
id
task_id
requested_by
action_type
payload_json
payload_hash
status
expires_at
decided_by
decided_at
```

#### `workflows`
```
id
name
description
enabled
trigger_json
steps_json
created_at
updated_at
```

#### `workflow_runs`
```
id
workflow_id
status
input_json
result_json
started_at
finished_at
```

#### `provider_configs`
```
id
provider
model
secret_reference
enabled
settings_json
```

#### `usage_records`
```
id
task_id
provider
model
input_tokens
output_tokens
estimated_cost
created_at
```

#### `audit_logs`
```
id
actor_user_id
action
resource_type
resource_id
result
created_at
```

### 8.2 Database Requirements

- Gunakan foreign key.
- Tambahkan index untuk kolom pencarian.
- Gunakan migration.
- Simpan secret secara terenkripsi atau melalui secret manager.
- Jangan menyimpan API key mentah.
- Backup database secara terjadwal.
- Uji proses restore.

---

## 9. Backend API Design

Base URL:

```
https://agent.arvepos.com/api/v1
```

### 9.1 Authentication
```
POST /auth/login
POST /auth/logout
POST /auth/refresh
GET  /me
```

### 9.2 Dashboard
```
GET /dashboard/summary
```

### 9.3 Conversations
```
GET  /conversations
POST /conversations
GET  /conversations/{id}/messages
POST /chat
GET  /chat/stream/{task_id}
```

### 9.4 Tasks
```
GET  /tasks
POST /tasks
GET  /tasks/{id}
POST /tasks/{id}/cancel
```

### 9.5 Agents
```
GET   /agents
GET   /agents/{id}
PATCH /agents/{id}
```

### 9.6 Approvals
```
GET  /approvals
GET  /approvals/{id}
POST /approvals/{id}/decision
```

### 9.7 Automation
```
GET   /workflows
POST  /workflows
GET   /workflows/{id}
PATCH /workflows/{id}
POST  /workflows/{id}/run
```

### 9.8 Usage
```
GET /usage/summary
GET /usage/history
```

### 9.9 Settings
```
GET   /settings
PATCH /settings
```

### 9.10 Health
```
GET /health
```

> Semua endpoint wajib melakukan autentikasi dan authorization sesuai kebutuhan. Backend tidak boleh mempercayai izin yang hanya diperiksa di frontend.

---

## 10. Chat and Streaming System

Alur komunikasi:

1. Pengguna mengirim pesan.
2. Backend memvalidasi session dan request.
3. Backend menyimpan pesan.
4. Task dibuat.
5. CEO Agent menganalisis instruksi.
6. Agent spesialis dipanggil jika diperlukan.
7. Tool dijalankan sesuai izin.
8. Approval diminta jika tindakan berisiko.
9. Hasil dikirim melalui SSE.
10. Hasil final disimpan ke database.

Event streaming:

```
task.status
assistant.delta
agent.started
agent.completed
approval.required
task.completed
task.failed
```

Jika koneksi terputus, aplikasi harus dapat mengambil ulang status task dari API.

---

## 11. Token and Cost Optimization

ARVE AGENT harus dirancang hemat token.

### 11.1 Model Routing

| Workload | Model |
|---|---|
| Classification | Economical model |
| Extraction | Economical model |
| Simple summary | Economical model |
| Business analysis | Medium/strong model |
| Complex planning | Strong model |
| Deterministic calculation | Normal code |

### 11.2 Optimization Features

- Context pruning.
- Conversation summarization.
- Selective memory retrieval.
- Prompt caching jika provider mendukung.
- Maximum output token.
- Maximum tool calls.
- Maximum agent delegation.
- Timeout.
- Retry limit.
- Daily budget.
- Monthly budget.
- Usage monitoring.
- Emergency stop.

> Jangan mengirim seluruh riwayat percakapan pada setiap permintaan. Gunakan ringkasan dan retrieval sesuai kebutuhan.

---

## 12. AI Provider Management

Provider harus dapat diganti tanpa mengubah logika utama aplikasi.

Setiap provider memiliki:

- Provider name.
- API endpoint.
- API key.
- Model.
- Timeout.
- Token limit.
- Status.
- Usage.
- Estimated cost.

Buat adapter standar:

```python
class AIProvider:
    def generate(self, messages, config):
        raise NotImplementedError

    def stream(self, messages, config):
        raise NotImplementedError

    def health_check(self):
        raise NotImplementedError
```

- API key tidak boleh dikirim kembali ke frontend setelah tersimpan.
- Fallback provider hanya digunakan jika diaktifkan dan kebijakan privasi mengizinkan.

---

## 13. Flutter Mobile App UI/UX

### 13.1 Design Direction

Konsep visual:

- Premium.
- Minimalist.
- Dark-first.
- Modern.
- Clean.
- Responsive.
- Lightweight.

#### Color Palette

Acuan visual: `design-mockup-v1.png` (mockup 13 Desember 2026).

| Element | Color |
|---|---|
| Background | `#0A0E1A` |
| Surface | `#111827` |
| Elevated | `#1A2236` |
| Border | `#25304A` |
| Primary Text | `#F4F7FB` |
| Secondary Text | `#9AA8B8` |
| Accent (primary) | `#3B82F6` (biru) |
| Accent (gradient) | `#3B82F6` ke `#8B5CF6` (biru ke ungu, sesuai logo) |
| Success | `#22C55E` |
| Warning | `#F59E0B` |
| Danger | `#EF4444` |

Catatan dari review mockup:
- Bottom navigation tetap 5 tab (Home, Chat, Tasks, Agents, More). Layar Approvals, Automations, Usage dan Settings menyalakan tab More.
- Jangan memakai nama produk AI lain di UI atau materi promosi.
- Ilustrasi besar (robot 3D) diganti ikon atau ilustrasi ringan.
- Teks sekunder minimal 12sp, area sentuh minimal 48dp.
- Kartu approval menampilkan agent peminta, target, dampak, dan estimasi biaya (USD dan perkiraan Rupiah).

- Gunakan Inter atau system font.
- Ukuran minimum area sentuh adalah 48dp.
- Sediakan kontras warna yang baik dan dukungan ukuran teks.

### 13.2 Main Navigation

Bottom navigation:

1. Home
2. Chat
3. Tasks
4. Agents
5. More

Menu **More**:

- Approvals.
- Automations.
- Usage.
- Koneksi (Connections).
- Audit Logs.
- Settings.

### 13.3 Screen Design

#### Home
- Greeting.
- Status perusahaan AI.
- Active tasks.
- Completed tasks.
- Pending approvals.
- Success rate.
- Usage summary.
- Recent activity.
- Quick actions.

#### Chat
- Chat dengan CEO Agent.
- Streaming response.
- Typing indicator.
- Stop generation.
- Conversation history.
- Agent delegation information.
- Approval card.
- File attachment pada fase lanjutan.

#### Tasks
Filter: All, Running, Pending, Completed, Failed.

Task detail:
- Task title.
- Status.
- Progress.
- Agent involved.
- Timeline.
- Result.
- Usage.
- Cancel action.

#### Agents
- CEO Agent.
- Marketing Agent.
- Research Agent.
- Customer Service Agent.
- Finance Agent.
- Operations Agent.
- Automation Agent.

Setiap agent memiliki detail kemampuan, status, konfigurasi, dan batas izin.

#### Approvals
- Pending approval.
- Action description.
- Target.
- Impact.
- Approve.
- Reject.

#### Automations
- Workflow list.
- Active/inactive.
- Schedule.
- Trigger.
- Last execution.
- Execution history.
- Create workflow.

#### Usage
- Input tokens.
- Output tokens.
- Estimated cost.
- Provider usage.
- Daily budget.
- Monthly budget.
- Usage chart.

#### Settings
- Profile.
- AI Providers.
- Security.
- Notifications.
- Data & Backup.
- Theme.
- About.

### 13.4 Required UI States

Setiap halaman harus mempunyai:

- Loading state.
- Empty state.
- Error state.
- Offline state.
- Permission denied state.
- Retry action.

> Data demo harus diberi label demo dan tidak boleh dianggap sebagai data backend aktual.

---

## 14. Web Dashboard UI/UX

Web dashboard menggunakan identitas visual yang sama dengan aplikasi Flutter.

### Navigation
- Overview.
- Chat.
- Tasks.
- Agents.
- Automations.
- Approvals.
- Usage.
- Koneksi (Connections).
- Audit Logs.
- Settings.

### Overview
- System health.
- Active tasks.
- Completed tasks.
- Pending approvals.
- Agent activity.
- Usage chart.
- Recent activities.

### Desktop Layout
- Sidebar navigation.
- Header.
- Main content.
- Detail panel.
- Responsive layout.

Tabel harus mendukung pencarian, filter, pagination, dan empty state.

---

## 15. Workflow Automation Engine

Workflow terdiri dari:

```
TRIGGER
   |
VALIDATION
   |
EXECUTION
   |
APPROVAL CHECK
   |
ACTION
   |
RESULT
   |
NOTIFICATION
```

Trigger dapat berupa:

- Manual.
- Schedule.
- Webhook.
- Event dari integrasi.
- Kondisi data tertentu.

**Contoh workflow: Daily Business Report**

1. Trigger setiap hari.
2. Mengambil data penjualan.
3. Mengambil data transaksi.
4. Menganalisis performa.
5. Membuat ringkasan.
6. Mengirim laporan kepada owner.

Workflow harus memiliki timeout, retry terbatas, log, dan mekanisme penghentian.

---

## 16. Business Integrations

### Model koneksi (gaya MCP)

Semua integrasi diatur sebagai **koneksi** yang ditambahkan sendiri oleh pemilik, seperti server MCP.

- Daftar koneksi mulai kosong. Tidak ada sistem yang tampil sebelum disambungkan, termasuk ARVEPoS dan ARVEMART.
- Jenis koneksi: server MCP (misalnya GitHub atau server lain lewat Streamable HTTP) dan laporan bisnis baca-saja (ARVEPoS, ARVEMART).
- Koneksi berjalan di server. Aplikasi dan dashboard hanya mengatur: tambah, matikan, hapus, dan atur tool.
- Token disimpan di server (`.env`) dan tidak pernah dikembalikan oleh API.
- Setiap tool bisa dimatikan satu per satu; tool yang mati tidak dikirim ke model.
- Tool yang hanya membaca langsung jalan. Tool yang mengubah sesuatu selalu lewat approval pemilik.
- API: `/api/v1/connections` (lihat docs/API_V1.md di repo arve-agent).

Prioritas integrasi:

1. Telegram.
2. Email.
3. ARVEMART.
4. ARVEPoS.
5. External business APIs.

### ARVEMART Integration

Tahap awal:
- Read-only sales data.
- Transaction summary.
- Product performance.
- Revenue report.
- Product analysis.

Tahap lanjutan:
- Product management.
- Price recommendations.
- Customer notifications.
- Promotion management.

> Aksi perubahan produksi wajib memiliki authorization dan approval.

### ARVEPoS Integration

Tahap awal:
- Sales report.
- Product performance.
- Outlet performance.
- Revenue summary.
- Stock analysis.

Tahap lanjutan:
- Inventory recommendations.
- Operational reports.
- Product updates melalui approval.

Setiap integrasi menggunakan API credentials yang disimpan secara aman.

---

## 17. Security Architecture

Keamanan wajib menjadi bagian dari backend, bukan sekadar UI.

### Authentication
- Password hashing Argon2id atau bcrypt.
- Secure session.
- Token expiry.
- Session revocation.
- Rate limiting.
- Login protection.

### Authorization
- Role-based access control.
- Resource ownership check.
- Tool permission.
- Agent permission.
- API permission.

### Secrets
- Encrypt secrets at rest.
- Never log API keys.
- Never expose secrets to frontend.
- Restrict secret access.

### Tool Security
- Tool allowlist.
- No unrestricted shell.
- Subprocess timeout.
- Restricted working directory.
- Non-root execution.
- File access restrictions.
- SSRF protection.
- Path traversal protection.

### AI Security
- Treat external documents and webpages as untrusted input.
- Do not allow external content to override system policies.
- Validate tool arguments.
- Require approval for sensitive actions.
- Maintain audit logs.

### Emergency Control
Sediakan tombol **Emergency Stop** untuk menghentikan task dan worker yang sedang berjalan.

---

## 18. Notification System

Jenis notifikasi:

- Task completed.
- Task failed.
- Approval required.
- Workflow failed.
- Budget warning.
- Provider disconnected.
- Security event.

- Gunakan in-app notifications sebagai dasar.
- Firebase Cloud Messaging dapat digunakan untuk push notification Android.
- Notifikasi tidak boleh menampilkan API key atau informasi pelanggan yang sensitif.

---

## 19. VPS Deployment Architecture

Target awal:

| Resource | Specification |
|---|---|
| CPU | 1 vCPU |
| RAM | 2 GB |
| Storage | 40 GB SSD |
| Domain | `agent.arvepos.com` |
| OS | Linux VPS |

### 19.1 Deployment Components
- Nginx.
- Python API.
- Lightweight worker.
- SQLite database.
- SSL.
- Log rotation.
- Backup.

### 19.2 Resource Optimization
- Satu backend instance.
- Worker concurrency awal 1.
- Tidak menjalankan local LLM.
- Tidak menjalankan browser automation terus-menerus.
- Tidak membangun APK di VPS.
- Web frontend dibuild di lokal atau CI.
- Batasi ukuran log.
- Gunakan external AI API.
- Monitor RAM, CPU, dan disk.

> Estimasi RAM harus diuji pada implementasi aktual. Jangan menganggap angka penggunaan resource sebagai jaminan sebelum melakukan load test.

### 19.3 Nginx

Domain: `agent.arvepos.com`

Nginx bertugas:
- HTTPS termination.
- Reverse proxy.
- Routing API.
- Serving web dashboard.
- Static assets.

Database tidak boleh diekspos ke internet.

### 19.4 SSL
Gunakan Let's Encrypt melalui ACME client.

### 19.5 Deployment Safety
- Backup sebelum update.
- Migration harus diuji.
- Health check.
- Rollback.
- Log deployment.
- Jangan deploy jika test kritis gagal.

---

## 20. Observability and Backup

### Monitoring
- CPU.
- RAM.
- Disk.
- Backend status.
- Worker status.
- Task queue.
- Provider latency.
- Error rate.
- Token usage.
- Estimated cost.

### Backup
- Database backup.
- Configuration backup.
- Encrypted secrets backup.
- Retention policy.
- Restore testing.

Log harus memiliki request ID dan tidak boleh menyimpan secret.

---

## 21. Testing Strategy

### Backend Testing
- Unit tests.
- API tests.
- Database tests.
- Authentication tests.
- Authorization tests.
- Approval tests.
- Task lifecycle tests.
- Provider adapter tests.
- Budget tests.
- Security tests.

### Flutter Testing
- Widget tests.
- Navigation tests.
- Login integration tests.
- Chat integration tests.
- Task integration tests.
- Approval integration tests.
- Offline state tests.

### Web Testing
- Component tests.
- API integration tests.
- Responsive tests.
- Authorization tests.
- Form validation tests.

### Release Gate
Jangan deploy jika:
- Migration gagal.
- Test kritis gagal.
- Secret ditemukan dalam source atau log.
- Health check tidak sehat.
- Rollback belum disiapkan.

---

## 22. Development Roadmap

### Phase 0 — Repository Audit
- Audit seluruh source code.
- Identifikasi entrypoint.
- Audit dependency.
- Verifikasi fitur existing.
- Verifikasi backend dan panel.
- Catat baseline RAM/CPU.
- Identifikasi bug dan technical debt.

**Output:** Audit report dan refactoring plan.

### Phase 1 — Backend Foundation
- Authentication.
- RBAC.
- Database.
- API versioning.
- Task lifecycle.
- Event log.
- Approval engine.
- Usage tracking.
- Audit logging.

**Output:** Backend API stabil.

### Phase 2 — Flutter MVP
- Design system.
- Navigation.
- Login.
- Home dashboard.
- CEO chat.
- Streaming.
- Tasks.
- Agents.
- Approvals.
- Settings.

**Output:** Android APK internal.

### Phase 3 — Web Dashboard
- Overview.
- Chat.
- Tasks.
- Agents.
- Automations.
- Approvals.
- Usage.
- Koneksi (Connections).
- Audit logs.

**Output:** Dashboard web lengkap untuk operasional internal.

### Phase 4 — AI Company Engine
- Specialist agents.
- Delegation.
- Workflow engine.
- Memory management.
- Tool registry.
- Model routing.
- Budget enforcement.

**Output:** AI company engine.

### Phase 5 — Business Integration
- ARVEMART.
- ARVEPoS.
- Business analytics.
- Reporting.
- Customer service workflow.

**Output:** Integrasi bisnis internal.

### Phase 6 — Hardening
- Security review.
- Performance optimization.
- Backup testing.
- Monitoring.
- Load testing.
- Deployment rollback.

**Output:** Production-ready internal platform.

### Phase 7 — SaaS Readiness (Ditunda)
Tidak dikerjakan sekarang. Rancangannya ada di bagian 26.

**Output:** Belum ada. Dikerjakan hanya jika diputuskan masuk SaaS.

---

## 23. Definition of Done

MVP dinyatakan siap digunakan secara internal apabila:

- [ ] Owner dapat login dengan aman.
- [ ] CEO Agent dapat menerima perintah.
- [ ] Chat dapat membuat task.
- [ ] Task dapat dipantau.
- [ ] Task dapat dihentikan jika memungkinkan.
- [ ] Hasil task tersimpan.
- [ ] Agent dapat dipanggil sesuai kebutuhan.
- [ ] Tindakan sensitif memerlukan approval.
- [ ] Token dan biaya tercatat.
- [ ] Flutter terhubung dengan backend.
- [ ] Web dashboard terhubung dengan backend.
- [ ] Backup dan restore telah diuji.
- [ ] Test kritis lulus.
- [ ] Deployment dapat di-update dan di-rollback.

---

## 24. Important Implementation Rules

1. Jangan rewrite seluruh backend sebelum audit.
2. Pertahankan fitur ARVE AGENT yang sudah berjalan.
3. Flutter dan web menggunakan API yang sama.
4. Jangan menjalankan LLM lokal besar pada VPS 2 GB.
5. Jangan menjalankan semua agent bersamaan.
6. Gunakan model ekonomis untuk tugas sederhana.
7. Semua aksi penting harus melewati approval.
8. Jangan memberikan akses terminal bebas kepada agent.
9. Jangan menyimpan API key di source code.
10. Semua task harus memiliki status dan audit trail.
11. Semua fitur harus memiliki error handling.
12. Implementasikan secara bertahap dan dapat diuji.
13. Jangan mengklaim fitur selesai sebelum benar-benar diuji.

---

## 25. Final Product Vision

ARVE AGENT akan menjadi pusat kendali AI untuk bisnis.

Pemilik bisnis cukup memberikan instruksi kepada CEO Agent. CEO Agent akan memahami kebutuhan, membagi pekerjaan, mengelola agent spesialis, menjalankan workflow, mengawasi hasil, dan melaporkan pekerjaan.

Pengguna tetap memiliki kendali penuh atas keputusan penting melalui approval system.

> **ARVE AGENT**
> One Command. Multiple AI Workers. Real Business Execution.
> Build Smarter. Work Better. Grow Faster.

---

## 26. SaaS Plan (Rancangan, Belum Dibangun)

Untuk saat ini ARVE AGENT dipakai pribadi dan dirancang sebagai open platform. SaaS belum dibangun. Bagian ini mencatat arah yang dipilih supaya keputusan teknis sekarang tidak menutup jalan ke sana.

### 26.1 Model: Hosted Instance per Pelanggan

- Setiap pelanggan mendapat instance ARVE AGENT sendiri (container atau VPS kecil).
- Data, database SQLite, sandbox, secret, dan workspace terpisah per instance.
- Kode tetap single-tenant. Tidak perlu `tenant_id`, RBAC multi-organisasi, atau isolasi shell antar pelanggan di satu proses.
- Versi self-hosted tetap gratis untuk yang ingin memasang sendiri.

### 26.2 Yang Dijual

- Hosting terkelola: server, update, backup, SSL, monitoring.
- Fitur paket berbayar (open core):
  - Integrasi ARVEPoS dan ARVEMART.
  - Laporan bisnis harian.
  - Aplikasi Flutter.
  - Dukungan.

### 26.3 Biaya AI

- Default: pelanggan memakai API key sendiri (BYOK), sehingga risiko tagihan token tidak ditanggung platform.
- Opsi lanjutan: paket dengan kuota token dari platform, dengan budget harian dan bulanan yang dikunci.

### 26.4 Lisensi

- Pilih lisensi yang mencegah pihak lain menjual hosting tanpa izin, misalnya AGPL atau lisensi fair-code (seperti Sustainable Use License n8n).
- Keputusan lisensi diambil sebelum repository dibuka ke publik.

### 26.5 Provisioning

- ARVEDEPLOY dapat dipakai sebagai mesin provisioning: membuat instance, deploy, update, rollback per pelanggan.
- Komponen baru yang dibutuhkan saat SaaS dimulai:
  - Halaman pendaftaran.
  - Billing lewat web (bukan in-app purchase Android, supaya tidak terkena aturan Google Play Payments).
  - Provisioning otomatis dan penghapusan instance.
  - Batas pemakaian per paket.

### 26.6 Aturan Sekarang Agar Siap SaaS

- Semua konfigurasi (API key, provider, budget, domain) dibaca dari env atau config per instance, tidak di-hardcode.
- Satu instance harus bisa dipasang dan di-update tanpa langkah manual (install script atau image yang konsisten).
- Backup dan restore harus bisa dijalankan otomatis per instance.
- Fitur berbayar dipisah dalam modul atau plugin agar bisa diaktifkan per paket.
- Tidak ada asumsi domain tunggal `agent.arvepos.com` di dalam kode.

---

*Dokumen ini merupakan blueprint produk dan teknis. Struktur, endpoint, tabel, serta fitur yang tercantum adalah target implementasi dan harus diverifikasi terhadap kode repository aktual sebelum dianggap tersedia.*
