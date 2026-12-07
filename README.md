# DWG Preview cho Outlook classic

Preview Handler cho Windows: bấm vào file `.dwg` / `.dxf` đính kèm để xem ngay trong khung đọc thư.

## Yêu cầu
- Windows 10/11, Outlook classic (đã dùng thử với Outlook 2019 64-bit)
- .NET Framework 4.7.2 trở lên, Microsoft Edge WebView2 Runtime
- Quyền quản trị để cài
- Để build: Node.js 22 trở lên và Internet

## Build và cài
1. Chạy `build.cmd`
2. Đóng Outlook, chạy `install.cmd`

Gỡ: `uninstall.cmd`. Báo lỗi: chạy `log.cmd` và xem `report.txt`.

Chi tiết: [HUONG-DAN.txt](HUONG-DAN.txt)

## Lưu ý
- Chỉ đăng ký cho `.dwg` và `.dxf`. Nếu đã có trình xem khác cho hai loại này, `install.cmd` sẽ hỏi trước. `check.cmd` liệt kê trạng thái hiện tại.
- Trình xem chạy trong tiến trình `prevhost.exe` riêng (AppID riêng), không dùng chung với các trình xem khác.
- `install.cmd` ghi vào `C:\Program Files\DwgPreview` và registry toàn máy.
- Trình xem có thể tải font từ Internet (cdn.jsdelivr.net).
- Bản vẽ có thể hiển thị khác AutoCAD.

## Giấy phép
GPL-3.0 (dùng LibreDWG).
