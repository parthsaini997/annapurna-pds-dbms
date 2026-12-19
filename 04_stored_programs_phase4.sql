USE Annapurna_PDS;

DELIMITER $$

-- Function 1: Monthly NFSA Entitlement Calculator
CREATE FUNCTION fn_calculate_monthly_entitlement(p_card_number CHAR(12))
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_scheme ENUM('AAY', 'PHH', 'Non-NFSA');
    DECLARE v_member_count INT DEFAULT 0;
    DECLARE v_quota_kg DECIMAL(10,2) DEFAULT 0.00;
    DECLARE CONTINUE HANDLER FOR NOT FOUND RETURN -1.00;

    SELECT Scheme_Type INTO v_scheme
    FROM Ration_Card
    WHERE Card_Number = p_card_number;

    SELECT COUNT(*) INTO v_member_count
    FROM Beneficiary_Member
    WHERE Card_Number = p_card_number;

    IF v_member_count = 0 THEN
        RETURN 0.00;
    END IF;

    CASE v_scheme
        WHEN 'AAY' THEN SET v_quota_kg = 35.00;
        WHEN 'PHH' THEN SET v_quota_kg = v_member_count * 5.00;
        WHEN 'Non-NFSA' THEN SET v_quota_kg = 15.00;
        ELSE SET v_quota_kg = 0.00;
    END CASE;

    RETURN v_quota_kg;
END$$

-- Function 2: Remaining Monthly Quota Checker
CREATE FUNCTION fn_get_remaining_monthly_quota(p_card_number CHAR(12), p_month_cycle CHAR(7))
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_total_entitlement DECIMAL(10,2);
    DECLARE v_already_disbursed DECIMAL(10,2) DEFAULT 0.00;
    DECLARE v_remaining DECIMAL(10,2);

    SET v_total_entitlement = fn_calculate_monthly_entitlement(p_card_number);
    IF v_total_entitlement < 0 THEN
        RETURN -1.00;
    END IF;

    SELECT IFNULL(SUM(ti.Quantity_Disbursed_KG), 0.00) INTO v_already_disbursed
    FROM Disbursement_Transaction dt
    INNER JOIN Transaction_Item ti ON dt.Transaction_ID = ti.Transaction_ID
    WHERE dt.Card_Number = p_card_number
      AND dt.Month_Cycle = p_month_cycle;

    SET v_remaining = v_total_entitlement - v_already_disbursed;
    IF v_remaining < 0 THEN
        RETURN 0.00;
    END IF;

    RETURN v_remaining;
END$$

-- Cursor 1: Depot Commodity Batch Depletion & Moisture Risk Scanner
CREATE PROCEDURE sp_generate_low_stock_batch_report(IN p_min_threshold_pct DECIMAL(5,2))
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_batch_id INT;
    DECLARE v_depot_name VARCHAR(120);
    DECLARE v_commodity VARCHAR(30);
    DECLARE v_orig_qty DECIMAL(12,2);
    DECLARE v_rem_qty DECIMAL(12,2);
    DECLARE v_moisture DECIMAL(5,2);
    DECLARE v_pct_left DECIMAL(6,2);
    DECLARE v_action_flag VARCHAR(60);

    DECLARE cur_batches CURSOR FOR
        SELECT cb.Batch_ID, d.Depot_Name, cb.Commodity_Type,
               cb.Original_Quantity_Quintals, cb.Remaining_Quantity_Quintals,
               cb.Moisture_Percentage
        FROM Commodity_Batch cb
        INNER JOIN Depot d ON cb.Depot_ID = d.Depot_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        DROP TEMPORARY TABLE IF EXISTS temp_batch_alerts;
        SELECT 'Error: Cursor failed while scanning Commodity_Batch records.' AS Status_Message;
    END;

    DROP TEMPORARY TABLE IF EXISTS temp_batch_alerts;
    CREATE TEMPORARY TABLE temp_batch_alerts (
        Batch_ID INT,
        Depot_Name VARCHAR(120),
        Commodity_Type VARCHAR(30),
        Remaining_Quintals DECIMAL(12,2),
        Percent_Remaining DECIMAL(6,2),
        Moisture_Pct DECIMAL(5,2),
        Alert_Status VARCHAR(60)
    );

    OPEN cur_batches;
    batch_loop: LOOP
        FETCH cur_batches INTO v_batch_id, v_depot_name, v_commodity, v_orig_qty, v_rem_qty, v_moisture;
        IF v_done = 1 THEN
            LEAVE batch_loop;
        END IF;

        SET v_pct_left = (v_rem_qty / v_orig_qty) * 100.00;
        IF v_pct_left <= p_min_threshold_pct AND v_moisture > 13.00 THEN
            SET v_action_flag = 'CRITICAL: LOW STOCK & HIGH MOISTURE';
        ELSEIF v_pct_left <= p_min_threshold_pct THEN
            SET v_action_flag = 'REORDER: BELOW THRESHOLD';
        ELSEIF v_moisture > 13.00 THEN
            SET v_action_flag = 'INSPECT: ELEVATED MOISTURE';
        ELSE
            SET v_action_flag = 'NORMAL';
        END IF;

        INSERT INTO temp_batch_alerts VALUES (
            v_batch_id, v_depot_name, v_commodity, v_rem_qty, v_pct_left, v_moisture, v_action_flag
        );
    END LOOP;
    CLOSE cur_batches;

    SELECT * FROM temp_batch_alerts ORDER BY Percent_Remaining ASC;
    DROP TEMPORARY TABLE IF EXISTS temp_batch_alerts;
END$$

-- Cursor 2: Monthly Beneficiary Ration Lifting & Dormant Card Audit
CREATE PROCEDURE sp_monthly_beneficiary_utilization_audit(IN p_month_cycle CHAR(7))
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_card_no CHAR(12);
    DECLARE v_scheme VARCHAR(20);
    DECLARE v_head_name VARCHAR(120);
    DECLARE v_fps_no VARCHAR(30);
    DECLARE v_entitled_kg DECIMAL(10,2);
    DECLARE v_lifted_kg DECIMAL(10,2);
    DECLARE v_audit_remark VARCHAR(50);

    DECLARE cur_ration_cards CURSOR FOR
        SELECT Card_Number, Head_Of_Family_Name, Scheme_Type, FPS_License_No
        FROM Ration_Card
        WHERE Card_Status = 'Active';

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        DROP TEMPORARY TABLE IF EXISTS temp_beneficiary_audit;
        SELECT 'Error: Failed during cursor traversal of Ration_Card records.' AS Error_Msg;
    END;

    DROP TEMPORARY TABLE IF EXISTS temp_beneficiary_audit;
    CREATE TEMPORARY TABLE temp_beneficiary_audit (
        Card_Number CHAR(12),
        Head_Of_Family VARCHAR(120),
        Scheme_Type VARCHAR(20),
        Assigned_FPS VARCHAR(30),
        Entitled_KG DECIMAL(10,2),
        Lifted_KG DECIMAL(10,2),
        Compliance_Status VARCHAR(50)
    );

    OPEN cur_ration_cards;
    card_loop: LOOP
        FETCH cur_ration_cards INTO v_card_no, v_head_name, v_scheme, v_fps_no;
        IF v_done = 1 THEN
            LEAVE card_loop;
        END IF;

        SET v_entitled_kg = fn_calculate_monthly_entitlement(v_card_no);

        SELECT IFNULL(SUM(ti.Quantity_Disbursed_KG), 0.00) INTO v_lifted_kg
        FROM Disbursement_Transaction dt
        INNER JOIN Transaction_Item ti ON dt.Transaction_ID = ti.Transaction_ID
        WHERE dt.Card_Number = v_card_no
          AND dt.Month_Cycle = p_month_cycle;

        IF v_lifted_kg = 0.00 THEN
            SET v_audit_remark = 'UNCLAIMED FIELD VERIFICATION NEEDED';
        ELSEIF v_lifted_kg < v_entitled_kg THEN
            SET v_audit_remark = 'PARTIALLY LIFTED';
        ELSE
            SET v_audit_remark = 'FULL QUOTA DISBURSED';
        END IF;

        INSERT INTO temp_beneficiary_audit VALUES (
            v_card_no, v_head_name, v_scheme, v_fps_no, v_entitled_kg, v_lifted_kg, v_audit_remark
        );
    END LOOP;
    CLOSE cur_ration_cards;

    SELECT * FROM temp_beneficiary_audit ORDER BY Card_Number;
    DROP TEMPORARY TABLE IF EXISTS temp_beneficiary_audit;
END$$

-- Stored Procedure 1: Atomic e-POS Ration Disbursement
CREATE PROCEDURE sp_process_ration_disbursement(
    IN p_card_number CHAR(12),
    IN p_fps_license VARCHAR(30),
    IN p_auth_status ENUM('Success', 'OTP-Fallback'),
    IN p_month_cycle CHAR(7),
    IN p_pos_device VARCHAR(80),
    IN p_commodity ENUM('Rice', 'Wheat', 'Coarse Grains', 'Pulses'),
    IN p_qty_kg DECIMAL(10,2),
    OUT p_transaction_id BIGINT,
    OUT p_total_billed DECIMAL(12,2),
    OUT p_status_message VARCHAR(200)
)
BEGIN
    DECLARE v_card_status ENUM('Active', 'Blocked', 'Surrendered');
    DECLARE v_scheme ENUM('AAY', 'PHH', 'Non-NFSA');
    DECLARE v_fps_status ENUM('Active', 'Suspended', 'Revoked');
    DECLARE v_rate DECIMAL(8,2);

    DECLARE EXIT HANDLER FOR 1062
    BEGIN
        ROLLBACK;
        SET p_transaction_id = NULL;
        SET p_total_billed = 0.00;
        SET p_status_message = 'Rejected (Error 1062): Ration already disbursed to this card for the given Month_Cycle.';
    END;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_transaction_id = NULL;
        SET p_total_billed = 0.00;
        SET p_status_message = 'Failed: Database constraint or execution error. Transaction rolled back.';
    END;

    START TRANSACTION;

    SELECT Card_Status, Scheme_Type INTO v_card_status, v_scheme
    FROM Ration_Card
    WHERE Card_Number = p_card_number;

    IF v_card_status IS NULL OR v_card_status <> 'Active' THEN
        ROLLBACK;
        SET p_transaction_id = NULL;
        SET p_total_billed = 0.00;
        SET p_status_message = 'Rejected: Ration card does not exist or is Blocked/Surrendered.';
    ELSE
        SELECT Operating_Status INTO v_fps_status
        FROM Fair_Price_Shop
        WHERE FPS_License_No = p_fps_license;

        IF v_fps_status IS NULL OR v_fps_status <> 'Active' THEN
            ROLLBACK;
            SET p_transaction_id = NULL;
            SET p_total_billed = 0.00;
            SET p_status_message = 'Rejected: Fair Price Shop is Suspended, Revoked, or not found.';
        ELSE
            SET v_rate = CASE
                WHEN v_scheme = 'AAY' AND p_commodity IN ('Wheat', 'Rice') THEN 1.00
                WHEN v_scheme = 'PHH' AND p_commodity IN ('Wheat', 'Rice') THEN 2.00
                WHEN p_commodity = 'Pulses' THEN 5.00
                ELSE 3.00
            END;

            SET p_total_billed = p_qty_kg * v_rate;

            INSERT INTO Disbursement_Transaction (
                Card_Number, FPS_License_No, Biometric_Auth_Status,
                Total_Amount_Charged, Month_Cycle, POS_Terminal_Device_ID
            ) VALUES (
                p_card_number, p_fps_license, p_auth_status,
                p_total_billed, p_month_cycle, p_pos_device
            );

            SET p_transaction_id = LAST_INSERT_ID();

            INSERT INTO Transaction_Item (
                Transaction_ID, Item_Line_No, Commodity_Type,
                Quantity_Disbursed_KG, Subsidized_Rate_Per_KG
            ) VALUES (
                p_transaction_id, 1, p_commodity, p_qty_kg, v_rate
            );

            COMMIT;
            SET p_status_message = 'Success: e-POS ration disbursement recorded atomically.';
        END IF;
    END IF;
END$$

-- Stored Procedure 2: Consignment Delivery Acknowledgement & Depot Stock Deduction
CREATE PROCEDURE sp_acknowledge_consignment_delivery(
    IN p_consignment_no VARCHAR(40),
    IN p_batch_id INT,
    IN p_odometer_end DECIMAL(12,1),
    IN p_condition VARCHAR(40),
    INOUT p_discrepancy_kg DECIMAL(10,2),
    OUT p_net_delivered_quintals DECIMAL(12,2)
)
BEGIN
    DECLARE v_gross DECIMAL(12,2);
    DECLARE v_tare DECIMAL(12,2);
    DECLARE v_status ENUM('Scheduled', 'In-Transit', 'Delivered', 'Discrepancy-Reported');
    DECLARE v_new_status ENUM('Scheduled', 'In-Transit', 'Delivered', 'Discrepancy-Reported');

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_net_delivered_quintals = -1.00;
        SELECT 'Error: Consignment acknowledgement failed. Check constraints or IDs.' AS Error_Alert;
    END;

    START TRANSACTION;

    SELECT Gross_Weight_Quintals, Tare_Weight_Quintals, Transit_Status
    INTO v_gross, v_tare, v_status
    FROM Dispatch_Consignment
    WHERE Consignment_No = p_consignment_no
    FOR UPDATE;

    IF v_gross IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Consignment_No not found.';
    END IF;

    SET p_discrepancy_kg = IFNULL(p_discrepancy_kg, 0.00);
    SET p_net_delivered_quintals = (v_gross - v_tare) + (p_discrepancy_kg / 100.00);

    IF p_discrepancy_kg < 0 THEN
        SET v_new_status = 'Discrepancy-Reported';
    ELSE
        SET v_new_status = 'Delivered';
    END IF;

    UPDATE Dispatch_Consignment
    SET Delivered_Timestamp = NOW(),
        Trip_Odometer_End = p_odometer_end,
        Received_Condition_Status = p_condition,
        Weighment_Discrepancy_KG = p_discrepancy_kg,
        Transit_Status = v_new_status,
        Dealer_Acknowledgement_Timestamp = NOW()
    WHERE Consignment_No = p_consignment_no;

    UPDATE Commodity_Batch
    SET Remaining_Quantity_Quintals = Remaining_Quantity_Quintals - (v_gross - v_tare)
    WHERE Batch_ID = p_batch_id;

    COMMIT;
END$$

-- Trigger 1: Pre-Disbursement NFSA Quota & Card Status Guard
CREATE TRIGGER trg_before_transaction_item_insert
BEFORE INSERT ON Transaction_Item
FOR EACH ROW
BEGIN
    DECLARE v_card_no CHAR(12);
    DECLARE v_month_cycle CHAR(7);
    DECLARE v_card_status ENUM('Active', 'Blocked', 'Surrendered');
    DECLARE v_remaining_kg DECIMAL(10,2);

    SELECT Card_Number, Month_Cycle INTO v_card_no, v_month_cycle
    FROM Disbursement_Transaction
    WHERE Transaction_ID = NEW.Transaction_ID;

    SELECT Card_Status INTO v_card_status
    FROM Ration_Card
    WHERE Card_Number = v_card_no;

    IF v_card_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Trigger Blocked: Ration_Card is Blocked or Surrendered.';
    END IF;

    SET v_remaining_kg = fn_get_remaining_monthly_quota(v_card_no, v_month_cycle);
    IF NEW.Quantity_Disbursed_KG > v_remaining_kg THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Trigger Blocked: Quantity_Disbursed_KG exceeds remaining monthly NFSA quota.';
    END IF;
END$$

-- Trigger 2: Tamper-Evident Depot Stock Audit Trail
CREATE TRIGGER trg_after_commodity_batch_update
AFTER UPDATE ON Commodity_Batch
FOR EACH ROW
BEGIN
    DECLARE v_reason VARCHAR(60);

    IF NEW.Remaining_Quantity_Quintals < 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Trigger Blocked: Remaining_Quantity_Quintals cannot be negative.';
    END IF;

    IF OLD.Remaining_Quantity_Quintals <> NEW.Remaining_Quantity_Quintals THEN
        IF NEW.Remaining_Quantity_Quintals < OLD.Remaining_Quantity_Quintals THEN
            SET v_reason = 'CONSIGNMENT_DISPATCH_DEDUCTION';
        ELSE
            SET v_reason = 'PROCUREMENT_ADJUSTMENT_INCREASE';
        END IF;

        INSERT INTO Batch_Stock_Audit_Log (
            Batch_ID, Depot_ID, Commodity_Type,
            Old_Remaining_Quintals, New_Remaining_Quintals, Change_Reason
        ) VALUES (
            NEW.Batch_ID, NEW.Depot_ID, NEW.Commodity_Type,
            OLD.Remaining_Quantity_Quintals, NEW.Remaining_Quantity_Quintals, v_reason
        );
    END IF;
END$$

DELIMITER ;

-- Sample Test Calls (Phase 4)
-- CALL sp_generate_low_stock_batch_report(85.00);
-- CALL sp_monthly_beneficiary_utilization_audit('11-2026');
-- SELECT Card_Number, Head_Of_Family_Name, Scheme_Type, fn_calculate_monthly_entitlement(Card_Number) AS Monthly_Quota_KG FROM Ration_Card;
-- SELECT Card_Number, Head_Of_Family_Name, fn_get_remaining_monthly_quota(Card_Number, '12-2026') AS Remaining_Dec_2026_KG FROM Ration_Card;
-- CALL sp_process_ration_disbursement('PB0198451201', 'PB-PTA-FPS-1042', 'Success', '12-2026', 'EPOS-PB-1042-A', 'Wheat', 20.00, @txn_id, @billed, @msg);
-- SELECT @txn_id AS Transaction_ID, @billed AS Total_Billed_INR, @msg AS Status_Message;
-- SET @disc_kg = -5.00;
-- CALL sp_acknowledge_consignment_delivery('CONS-2026-0092', 3, 28962.0, '1 Bag Damp', @disc_kg, @net_qtl);
-- SELECT @disc_kg AS Discrepancy_KG, @net_qtl AS Net_Delivered_Quintals;
-- SELECT * FROM Batch_Stock_Audit_Log;
