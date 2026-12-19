USE Annapurna_PDS;

-- Query 1: Verify all 12 normalized tables & inspect constraints
SHOW TABLES;
DESCRIBE Dispatch_Consignment;
DESCRIBE Disbursement_Transaction;

-- Query 2: End-to-End Supply Chain Logistics JOIN
SELECT
    dc.Consignment_No,
    d.Depot_Name AS Origin_Depot,
    tv.Registration_No AS Truck_No,
    tv.Transporter_Company_Name,
    fps.FPS_License_No,
    fps.Dealer_Name AS Destination_Dealer,
    (dc.Gross_Weight_Quintals - dc.Tare_Weight_Quintals) AS Net_Grain_Quintals,
    dc.Transit_Status,
    dc.Weighment_Discrepancy_KG
FROM Dispatch_Consignment dc
INNER JOIN Depot d ON dc.Origin_Depot_ID = d.Depot_ID
INNER JOIN Transport_Vehicle tv ON dc.Vehicle_Registration_No = tv.Registration_No
INNER JOIN Fair_Price_Shop fps ON dc.Destination_FPS_License_No = fps.FPS_License_No;

-- Query 3: Lossless Beneficiary Disbursement Receipt JOIN
SELECT
    dt.Transaction_ID,
    dt.Month_Cycle,
    rc.Card_Number,
    rc.Head_Of_Family_Name,
    rc.Scheme_Type,
    fps.Dealer_Name AS Shop_Dealer,
    ti.Item_Line_No,
    ti.Commodity_Type,
    ti.Quantity_Disbursed_KG,
    ti.Subsidized_Rate_Per_KG,
    (ti.Quantity_Disbursed_KG * ti.Subsidized_Rate_Per_KG) AS Line_Total_INR
FROM Disbursement_Transaction dt
INNER JOIN Ration_Card rc ON dt.Card_Number = rc.Card_Number
INNER JOIN Fair_Price_Shop fps ON dt.FPS_License_No = fps.FPS_License_No
INNER JOIN Transaction_Item ti ON dt.Transaction_ID = ti.Transaction_ID
ORDER BY dt.Transaction_ID, ti.Item_Line_No;

-- Query 4: Vigilance Inspection & Penalty Summary JOIN
SELECT
    a.Audit_ID,
    DATE(a.Audit_Date) AS Audit_Date,
    i.Inspector_Name,
    i.Cadre_Rank,
    fps.FPS_License_No,
    fps.Dealer_Name,
    a.Physical_Stock_Variance_Quintals,
    a.Weighing_Scale_Compliance_Flag,
    a.Penalty_Imposed_Amount,
    a.Audit_Remarks
FROM Audit a
INNER JOIN Inspector i ON a.Inspector_Employee_ID = i.Inspector_Employee_ID
INNER JOIN Fair_Price_Shop fps ON a.FPS_License_No = fps.FPS_License_No;

-- Query 5: UNIQUE Composite Key Test (Expected Error 1062)
INSERT INTO Disbursement_Transaction (Card_Number, FPS_License_No, Biometric_Auth_Status, Total_Amount_Charged, Month_Cycle, POS_Terminal_Device_ID)
VALUES ('PB0198451201', 'PB-PTA-FPS-1042', 'Success', 35.00, '11-2026', 'EPOS-PB-1042-A');

-- Query 6: FOREIGN KEY Integrity Test (Expected Error 1452)
INSERT INTO Ration_Card (Card_Number, Head_Of_Family_Name, Scheme_Type, Issue_Date, FPS_License_No, Assignment_Effective_Date)
VALUES ('PB9999999999', 'Test User', 'PHH', '2026-11-01', 'INVALID-FPS-999', '2026-11-01');
