USE Annapurna_PDS;

-- 1. Insert Depots
INSERT INTO Depot (Depot_Name, Street_Address, District, State, Pincode, Total_Storage_Capacity_MT, Current_Occupancy_MT) VALUES
('FCI Central Godown Rajpura', 'NH-44 Industrial Focal Point', 'Patiala', 'Punjab', '140401', 15000.00, 9450.50),
('PUNSUP Regional Warehouse Banur', 'Ambala-Chandigarh Highway', 'SAS Nagar', 'Punjab', '140601', 8500.00, 5120.00);

-- 2. Insert Depot_Contact_Number
INSERT INTO Depot_Contact_Number (Depot_ID, Contact_Number) VALUES
(1, '+91-1762-224510'),
(1, '+91-98150-44210'),
(2, '+91-1762-251890');

-- 3. Insert Commodity_Batch
INSERT INTO Commodity_Batch (Depot_ID, Commodity_Type, Procurement_Date, Quality_Grade, Moisture_Percentage, Original_Quantity_Quintals, Remaining_Quantity_Quintals) VALUES
(1, 'Wheat', '2026-04-18', 'Grade-A', 11.80, 4500.00, 3820.00),
(1, 'Rice', '2026-10-05', 'Grade-A', 12.50, 3200.00, 2950.00),
(2, 'Pulses', '2026-09-12', 'Standard', 13.40, 1200.00, 980.00);

-- 4. Insert Fair_Price_Shop
INSERT INTO Fair_Price_Shop (FPS_License_No, Dealer_Name, Locality, SubDistrict, District, Pincode, Operating_Status, Contact_Phone, Assigned_Quota_Cap_Quintals) VALUES
('PB-PTA-FPS-1042', 'Gurpreet Singh', 'Ward 7, Main Bazaar', 'Rajpura', 'Patiala', '140401', 'Active', '+91-98761-33219', 250.00),
('PB-SAS-FPS-2089', 'Ramesh Kumar Sharma', 'Village Jansla', 'Dera Bassi', 'SAS Nagar', '140601', 'Active', '+91-98142-77654', 180.00);

-- 5. Insert Transport_Vehicle
INSERT INTO Transport_Vehicle (Registration_No, Vehicle_Type, Max_Load_Capacity_MT, Transporter_Company_Name, Driver_License_No, Fitness_Certificate_Expiry) VALUES
('PB11-CK-8492', 'Heavy Truck', 18.00, 'Satluj Logistics Corp', 'PB11-20180045912', '2027-08-30'),
('PB65-AT-3310', 'Medium Goods Carrier', 10.50, 'Shivalik Freight Movers', 'PB65-20200019834', '2027-05-15');

-- 6. Insert Dispatch_Consignment
INSERT INTO Dispatch_Consignment (Consignment_No, Origin_Depot_ID, Vehicle_Registration_No, Destination_FPS_License_No, Dispatch_Timestamp, Delivered_Timestamp, Gross_Weight_Quintals, Tare_Weight_Quintals, Transit_Status, Gate_Pass_Number, Depot_Officer_Signoff, Trip_Odometer_Start, Trip_Odometer_End, Received_Condition_Status, Weighment_Discrepancy_KG, Dealer_Acknowledgement_Timestamp) VALUES
('CONS-2026-0091', 1, 'PB11-CK-8492', 'PB-PTA-FPS-1042', '2026-11-01 08:15:00', '2026-11-01 10:05:00', 245.50, 95.50, 'Delivered', 'GP-RJP-7741', 'H.S. Gill (Depot Mgr)', 45210.5, 45238.0, 'Intact Seals', 0.00, '2026-11-01 10:20:00'),
('CONS-2026-0092', 2, 'PB65-AT-3310', 'PB-SAS-FPS-2089', '2026-11-03 09:00:00', '2026-11-03 10:30:00', 162.00, 62.00, 'Discrepancy-Reported', 'GP-BNR-3109', 'A.K. Verma (Inspector)', 28940.0, 28959.5, '2 Bags Torn', -14.50, '2026-11-03 10:45:00');

-- 7. Insert Ration_Card
INSERT INTO Ration_Card (Card_Number, Head_Of_Family_Name, Scheme_Type, Issue_Date, Card_Status, FPS_License_No, Assignment_Effective_Date) VALUES
('PB0198451201', 'Balwinder Kaur', 'AAY', '2021-06-15', 'Active', 'PB-PTA-FPS-1042', '2021-07-01'),
('PB0198451202', 'Suresh Chand', 'PHH', '2022-03-10', 'Active', 'PB-SAS-FPS-2089', '2022-04-01');

-- 8. Insert Beneficiary_Member
INSERT INTO Beneficiary_Member (Card_Number, Member_Seq_No, Full_Name, Date_Of_Birth, Gender, Relationship_To_Head, Aadhaar_Ref_Token) VALUES
('PB0198451201', 1, 'Balwinder Kaur', '1974-05-12', 'Female', 'Self', 'UIDAI-TOK-9981A778'),
('PB0198451201', 2, 'Manpreet Singh', '2001-11-23', 'Male', 'Son', 'UIDAI-TOK-9981A78C'),
('PB0198451202', 1, 'Suresh Chand', '1980-08-19', 'Male', 'Self', 'UIDAI-TOK-5542D10E'),
('PB0198451202', 2, 'Sunita Devi', '1983-02-14', 'Female', 'Spouse', 'UIDAI-TOK-5542D11F');

-- 9. Insert Disbursement_Transaction
INSERT INTO Disbursement_Transaction (Card_Number, FPS_License_No, Transaction_Timestamp, Biometric_Auth_Status, Total_Amount_Charged, Month_Cycle, POS_Terminal_Device_ID) VALUES
('PB0198451201', 'PB-PTA-FPS-1042', '2026-11-05 11:12:40', 'Success', 35.00, '11-2026', 'EPOS-PB-1042-A'),
('PB0198451202', 'PB-SAS-FPS-2089', '2026-11-06 16:40:15', 'OTP-Fallback', 40.00, '11-2026', 'EPOS-PB-2089-B');

-- 10. Insert Transaction_Item
INSERT INTO Transaction_Item (Transaction_ID, Item_Line_No, Commodity_Type, Quantity_Disbursed_KG, Subsidized_Rate_Per_KG) VALUES
(1, 1, 'Wheat', 25.00, 1.00),
(1, 2, 'Rice', 10.00, 1.00),
(2, 1, 'Wheat', 15.00, 2.00),
(2, 2, 'Pulses', 2.00, 5.00);

-- 11. Insert Inspector
INSERT INTO Inspector (Inspector_Employee_ID, Inspector_Name, Cadre_Rank, Assigned_Jurisdiction_Zone, Official_Email, Phone_Number) VALUES
('DFSO-PB-401', 'Rajinder Pal Singh', 'District Food & Supplies Officer', 'Patiala-Rajpura Zone', 'rp.singh@punjabfood.gov.in', '+91-98155-10203'),
('AFSO-PB-512', 'Neha Sharma', 'Assistant Food & Supplies Officer', 'SAS Nagar-Dera Bassi Zone', 'neha.sharma@punjabfood.gov.in', '+91-98720-65432');

-- 12. Insert Audit
INSERT INTO Audit (Inspector_Employee_ID, FPS_License_No, Audit_Date, Physical_Stock_Variance_Quintals, Weighing_Scale_Compliance_Flag, Penalty_Imposed_Amount, Audit_Remarks) VALUES
('DFSO-PB-401', 'PB-PTA-FPS-1042', '2026-11-08 14:30:00', 0.00, TRUE, 0.00, 'Digital e-POS stock matches physical godown register.'),
('AFSO-PB-512', 'PB-SAS-FPS-2089', '2026-11-09 15:15:00', -1.25, FALSE, 2500.00, 'Unexplained wheat shortage of 1.25 quintals; scale calibration expired.');
