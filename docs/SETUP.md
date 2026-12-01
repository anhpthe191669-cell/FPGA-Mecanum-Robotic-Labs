# Chuẩn bị môi trường và an toàn

## Phần mềm

1. Cài Gowin EDA với device database GW5A-25A.
2. Mở `project/robot_gamepad_v4.gprj`; xác nhận device là `GW5A-LV25UG324C2/I1`.
3. Dùng simulator Verilog để chạy testbench của lab. Mỗi testbench cần biên dịch cùng module RTL được kiểm tra.
4. Lưu một bản sao project ban đầu trước khi chỉnh sửa. Tạo nhánh Git hoặc copy thư mục riêng cho từng lab.

## Phần cứng

- Board ACG525, cáp nạp, nguồn đúng yêu cầu của board.
- Cảm biến line và gamepad/receiver chỉ cho các lab cần thiết.
- Motor chỉ được nối qua driver phù hợp; dùng nguồn motor riêng. Kiểm tra sơ đồ thực tế và nối chung GND khi giao tiếp logic trực tiếp yêu cầu.
- Kiểm tra pin constraints trong `project/src/robot_gamepad_v4.cst`. Không tự suy đoán chân FPGA.

## Quy trình build

1. Mở project bằng Gowin EDA và kiểm tra top `robot_gamepad_v4_top`.
2. Build trước khi sửa để xác nhận toolchain và thiết bị hoạt động.
3. Với lab module-level, tạo testbench riêng và giảm tham số timing để mô phỏng nhanh.
4. Sau khi sửa, build lại; ghi commit/hash mã nguồn, tham số và phiên bản tool vào báo cáo.
5. Chỉ nạp board sau khi build thành công và rà soát pinout.

`project/build.tcl` là script cho `gw_sh`; nếu chạy từ PowerShell, mở Gowin Shell hoặc thêm `gw_sh` vào PATH. Một số tùy chọn regular-I/O có thể cần bật trong GUI theo ghi chú của project.

## An toàn bắt buộc

- Không bao giờ nối motor vào chân FPGA.
- Lần đầu thử mỗi kênh: tháo tải hoặc kê bánh khỏi mặt bàn, giới hạn dòng nguồn và xác nhận chiều/quy tắc dừng bằng một motor.
- Ngắt nguồn trước khi đổi dây, driver, pin hoặc cơ khí.
- Có người hướng dẫn giám sát khi chạy robot trên sàn. Dùng công tắc/ngắt nguồn motor độc lập để dừng khẩn cấp; phím BACK trong RTL không thay thế thiết bị đó.
- Không kết luận radio-disconnect được xử lý an toàn chỉ từ việc rút receiver USB. RTL chưa dùng `pad_link` hoặc watchdog độ mới của report để khóa motor.

## Quy tắc lưu bằng chứng

Mỗi log/ảnh/video cần ghi lab, ngày, board, phiên bản mã nguồn, thông số nguồn, simulator/tool, điều kiện test và kết quả. Không đăng công khai ảnh có mặt người, thông tin Wi-Fi, serial number hoặc dữ liệu cá nhân.
