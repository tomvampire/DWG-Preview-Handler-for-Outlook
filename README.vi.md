[English](README.md) | **Tiếng Việt**

# DWG Preview Handler cho Outlook (classic)

Xem file `.dwg` và `.dxf` đính kèm ngay trong khung đọc thư của Outlook, giống cách xem PDF. Đây là Preview Handler của Windows, không phải add-in Outlook, nên cũng dùng được trong khung xem trước của File Explorer.

## Yêu cầu
- Windows 10/11 và **Outlook classic** (đã phát triển và thử với Outlook 2019 64-bit)
- .NET Framework 4.7.2 trở lên, Microsoft Edge WebView2 Runtime
- Quyền quản trị để cài
- Để build từ mã nguồn: Node.js 22 trở lên và Internet

**Không** dùng được với new Outlook, Outlook trên web, Outlook cho Mac hay điện thoại, vì các bản này không hỗ trợ Preview Handler của Windows.

## Cài đặt
**Từ bản Release (không cần build):**
1. Tải `DwgPreview-vX.Y.Z.zip` ở mục [Releases](../../releases). Không dùng "Source code (zip)" vì không có file đã build.
2. Chuột phải file zip > Properties > đánh dấu **Unblock** (nếu có) > OK, rồi giải nén.
3. Đóng Outlook, chạy `install.cmd` và chọn **Yes** khi Windows hỏi quyền quản trị.
4. Mở Outlook và bấm vào file `.dwg` đính kèm.

**Từ mã nguồn:** chạy `build.cmd` trước, rồi `install.cmd`.

Gỡ: đóng Outlook và chạy `uninstall.cmd`.

## An toàn
- Chỉ đăng ký cho `.dwg` và `.dxf`. Không đổi trình xem PDF hay add-in Outlook nào.
- Nếu phần mềm khác đang xem trước DWG/DXF, `install.cmd` hỏi trước khi thay, và `uninstall.cmd` khôi phục lại.
- Chạy trong tiến trình `prevhost.exe` riêng (AppID riêng), nên nếu treo hoặc lỗi cũng không ảnh hưởng trình xem khác. Không bao giờ tắt tiến trình dùng chung.
- `check.cmd` liệt kê trình xem và add-in Outlook hiện tại (chỉ đọc). `install.cmd` in ra những gì nó đã thay đổi.
- Nếu có file đang bị sử dụng, bộ cài dừng mà không đổi gì. Đóng Outlook và khung xem trước của Explorer, hoặc khởi động lại máy, rồi chạy lại.
- Nên tạo restore point trước khi cài trên máy quan trọng.

## Xử lý lỗi
| Hiện tượng | Cách xử lý |
|---|---|
| "no previewer installed" | Chạy lại `install.cmd` bằng quyền admin rồi khởi động lại. Trong Outlook: File > Options > Trust Center > Trust Center Settings > Attachment Handling > Attachment and Document Previewers, mục "DWG Preview Handler" phải được đánh dấu |
| Vẫn lỗi | Chạy `diagnose.cmd` và `log.cmd`, rồi xem `diag.txt` và `report.txt` (có thể chứa tên tài khoản Windows của bạn) |

Chi tiết: [HUONG-DAN.txt](HUONG-DAN.txt) (tiếng Việt), [GUIDE.txt](GUIDE.txt) (tiếng Anh).

## Hạn chế
- Bản vẽ được vẽ bằng thư viện mã nguồn mở, không phải AutoCAD. Một số đối tượng, font, hatch hoặc block có thể hiển thị khác hoặc bị thiếu, và file rất lớn có thể không mở được. Luôn dùng AutoCAD khi cần kiểm tra chính xác.
- Trình xem có thể tải font từ Internet (cdn.jsdelivr.net), nên khi không có mạng chữ có thể khác.
- File phát hành chưa được ký số, nên Windows có thể hiện cảnh báo.

## Giấy phép
GPL-3.0, vì dùng LibreDWG. Xem [LICENSE](LICENSE).
