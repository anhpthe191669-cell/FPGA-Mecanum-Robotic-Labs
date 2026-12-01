# Đưa bộ lab lên GitHub

## 1. Tạo repository

1. Cài **Git for Windows** từ trang chính thức: https://git-scm.com/download/win
2. Đăng nhập GitHub, chọn **New repository**.
3. Đặt tên `FPGA-Mecanum-Robot-Labs`; chọn **Private** ở bước đầu.
4. Chưa chọn tạo README, `.gitignore` hoặc license trên GitHub vì các file này đã có trong thư mục local.
5. Chưa đổi sang Public trước khi kiểm tra quyền phát hành mã nguồn, tài liệu và Gowin IP trong `project/src/gowin_pll60.v`.

## 2. Commit thư mục local

Mở PowerShell và chạy (điều chỉnh đường dẫn nếu đã chuyển thư mục):

```powershell
cd "C:\Users\ADMIN\Documents\ChatGPT\Thang may\v4\FPGA-Mecanum-Robot-Labs"
git init -b main
git add README.md .gitignore CONTRIBUTING.md docs labs project
git status
git commit -m "Add six FPGA Mecanum robot labs"
```

Ở lần đầu, Git có thể yêu cầu cấu hình tên/email commit. Dùng danh tính bạn muốn công khai trong lịch sử commit:

```powershell
git config --global user.name "Ten cua ban"
git config --global user.email "email-github-cua-ban"
```

## 3. Kết nối remote và push

Thay `<TEN_TAI_KHOAN>` bằng GitHub username của bạn:

```powershell
git remote add origin https://github.com/<TEN_TAI_KHOAN>/FPGA-Mecanum-Robot-Labs.git
git push -u origin main
```

GitHub sẽ yêu cầu xác thực qua browser/credential manager. Không dán access token vào file, chat, URL hoặc commit. Nếu đã thêm nhầm remote, xem lại bằng `git remote -v` trước khi thay đổi.

## 4. Các lần cập nhật sau

```powershell
git status
git add docs labs project README.md
git commit -m "Describe lab update"
git push
```

Xem trang repository trên GitHub và mở từng README để kiểm tra link, bảng và hiển thị tiếng Việt.

## Trước khi chuyển repository sang Public

- Xác nhận bạn có quyền chia sẻ project, tài liệu, hình ảnh và mọi mã nguồn bên thứ ba.
- `project/src/gowin_pll60.v` có thông báo bản quyền của Gowin Semiconductor Corporation; kiểm tra điều khoản Gowin IP trước khi phân phối. Nếu không được phép phân phối, loại file IP đó khỏi repo và viết hướng dẫn tự sinh lại bằng công cụ Gowin.
- Chọn license phù hợp cho phần nội dung do bạn sở hữu. Không gắn license cho mã bên thứ ba khi không có quyền.
- Rà soát ảnh/video để loại thông tin cá nhân, thông tin đăng nhập, Wi-Fi, serial number và dữ liệu không được phép công khai.
- Kiểm tra `git status` và `git diff --cached` trước mỗi commit; không commit bitstream, token, private key, file log hoặc build output.
