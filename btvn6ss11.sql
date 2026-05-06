/*
   1. Phân tích I/O:
      - Đầu vào (IN): 
        + p_patient_id (INT): Mã bệnh nhân.
        + p_medicine_id (INT): Mã thuốc.
        + p_quantity (INT): Số lượng thuốc kê đơn.
        + p_discount_code (VARCHAR): Mã giảm giá.
      - Đầu ra (OUT): 
        + p_status_message (VARCHAR): Dùng tham số loại OUT để trả về thông báo trạng thái. 
          Lý do: OUT parameter cho phép gán giá trị kết quả vào một biến bên ngoài khi gọi Procedure, 
          giúp ứng dụng (Backend) dễ dàng "hứng" thông báo lỗi hoặc thành công để hiển thị lên UI.

   2. Thiết kế luồng (Sơ đồ tuần tự):
      - BƯỚC 1: Tiếp nhận đầu vào. Kiểm tra tính hợp lệ của Số lượng (chặn số lượng <= 0).
      - BƯỚC 2: Truy xuất (SELECT) số lượng tồn kho (stock) và đơn giá (price) từ bảng Medicines.
                -> Lưu tạm vào Biến cục bộ (v_stock, v_price).
      - BƯỚC 3: Rẽ nhánh kiểm tra Tồn kho:
          + NẾU p_quantity > v_stock: Gán thông báo "Thất bại: Kho không đủ thuốc" và KẾT THÚC.
          + NẾU ĐỦ: Chuyển sang Bước 4.
      - BƯỚC 4: Cập nhật (UPDATE) giảm số lượng tồn kho trong bảng Medicines.
      - BƯỚC 5: Tính tiền. 
                -> Lưu tạm vào Biến cục bộ (v_total_cost = p_quantity * v_price).
      - BƯỚC 6: Rẽ nhánh giảm giá:
          + NẾU p_discount_code = 'NV-RIKKEI': v_total_cost = v_total_cost * 0.5.
          + NGƯỢC LẠI (Null hoặc mã sai): Giữ nguyên v_total_cost.
      - BƯỚC 7: Cập nhật (UPDATE) cộng dồn v_total_cost vào total_due trong bảng Patient_Invoices.
      - BƯỚC 8: Gán thông báo "Thành công: Đã xử lý đơn thuốc" và KẾT THÚC.
*/

-- 1. Khởi tạo Database và Bảng mẫu
DROP TABLE IF EXISTS Medicines;
DROP TABLE IF EXISTS Patient_Invoices;

CREATE TABLE Medicines (
    medicine_id INT PRIMARY KEY,
    name VARCHAR(100),
    price DECIMAL(15,2),
    stock INT
);

CREATE TABLE Patient_Invoices (
    patient_id INT PRIMARY KEY,
    total_due DECIMAL(15,2) DEFAULT 0
);
INSERT INTO Medicines (medicine_id, name, price, stock) VALUES
(1, 'Paracetamol', 10000.00, 50),
(2, 'Amoxicillin', 25000.00, 5);

INSERT INTO Patient_Invoices (patient_id, total_due) VALUES
(101, 0.00),
(102, 50000.00);

-- 2. Triển khai Stored Procedure
DROP PROCEDURE IF EXISTS ProcessPrescription;

DELIMITER //

CREATE PROCEDURE ProcessPrescription(
    IN p_patient_id INT,
    IN p_medicine_id INT,
    IN p_quantity INT,
    IN p_discount_code VARCHAR(50),
    OUT p_status_message VARCHAR(100)
)
BEGIN
    -- Khai báo biến cục bộ
    DECLARE v_stock INT;
    DECLARE v_price DECIMAL(15,2);
    DECLARE v_total_cost DECIMAL(15,2);

    -- Bẫy lỗi dữ liệu đầu vào không hợp lệ (số lượng <= 0) để bảo vệ tồn kho
    IF p_quantity <= 0 THEN
        SET p_status_message = 'Thất bại: Số lượng kê đơn không hợp lệ.';
    ELSE
        -- Lấy thông tin tồn kho và giá thuốc
        SELECT stock, price INTO v_stock, v_price 
        FROM Medicines 
        WHERE medicine_id = p_medicine_id;

        -- Kiểm tra thuốc có tồn tại không
        IF v_stock IS NULL THEN
            SET p_status_message = 'Thất bại: Mã thuốc không tồn tại.';
        
        -- Kiểm tra Out of stock
        ELSEIF p_quantity > v_stock THEN
            SET p_status_message = 'Thất bại: Kho không đủ thuốc';
        
        ELSE
            UPDATE Medicines 
            SET stock = stock - p_quantity 
            WHERE medicine_id = p_medicine_id;

            SET v_total_cost = p_quantity * v_price;

            IF p_discount_code = 'NV-RIKKEI' THEN
                SET v_total_cost = v_total_cost * 0.5;
            END IF;

            UPDATE Patient_Invoices 
            SET total_due = total_due + v_total_cost 
            WHERE patient_id = p_patient_id;

            SET p_status_message = 'Thành công: Đã xử lý đơn thuốc';
        END IF;
    END IF;
END //

DELIMITER ;
CALL ProcessPrescription(101, 1, 10, NULL, @msg1);



SELECT @msg1 AS KichBan1_Status;
-- Kiểm tra lại tồn kho và nợ (Tồn kho Med 1 còn 40, Nợ Patient 101 là 100,000)

CALL ProcessPrescription(102, 2, 2, 'NV-RIKKEI', @msg2);
SELECT @msg2 AS KichBan2_Status;

CALL ProcessPrescription(101, 2, 10, NULL, @msg3);
SELECT @msg3 AS KichBan3_Status;
-- Hệ thống chặn lại, tồn kho và công nợ giữ nguyên.