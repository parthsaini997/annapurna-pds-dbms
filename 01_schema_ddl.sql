-- Annapurna PDS: Phase 2 & 3 Relational Schema (MySQL 8.0+)
CREATE DATABASE IF NOT EXISTS Annapurna_PDS;
USE Annapurna_PDS;

-- 1. Depot
CREATE TABLE Depot (
    Depot_ID INT AUTO_INCREMENT PRIMARY KEY,
    Depot_Name VARCHAR(120) NOT NULL,
    Street_Address VARCHAR(150) NOT NULL,
    District VARCHAR(60) NOT NULL,
    State VARCHAR(60) NOT NULL,
    Pincode CHAR(6) NOT NULL,
    Total_Storage_Capacity_MT DECIMAL(12,2) NOT NULL CHECK (Total_Storage_Capacity_MT > 0),
    Current_Occupancy_MT DECIMAL(12,2) NOT NULL DEFAULT 0.00 CHECK (Current_Occupancy_MT >= 0),
    CHECK (Current_Occupancy_MT <= Total_Storage_Capacity_MT)
);

-- 2. Depot_Contact_Number (1NF Multivalued Attribute Table)
CREATE TABLE Depot_Contact_Number (
    Depot_ID INT NOT NULL,
    Contact_Number VARCHAR(20) NOT NULL,
    PRIMARY KEY (Depot_ID, Contact_Number),
    FOREIGN KEY (Depot_ID) REFERENCES Depot(Depot_ID) ON DELETE CASCADE
);

-- 3. Commodity_Batch
CREATE TABLE Commodity_Batch (
    Batch_ID INT AUTO_INCREMENT PRIMARY KEY,
    Depot_ID INT NOT NULL,
    Commodity_Type ENUM('Rice', 'Wheat', 'Coarse Grains', 'Pulses') NOT NULL,
    Procurement_Date DATE NOT NULL,
    Quality_Grade ENUM('Grade-A', 'Standard', 'Substandard') NOT NULL,
    Moisture_Percentage DECIMAL(5,2) NOT NULL CHECK (Moisture_Percentage BETWEEN 0.00 AND 100.00),
    Original_Quantity_Quintals DECIMAL(12,2) NOT NULL CHECK (Original_Quantity_Quintals > 0),
    Remaining_Quantity_Quintals DECIMAL(12,2) NOT NULL CHECK (Remaining_Quantity_Quintals >= 0),
    CHECK (Remaining_Quantity_Quintals <= Original_Quantity_Quintals),
    CHECK (Quality_Grade <> 'Grade-A' OR Moisture_Percentage <= 14.00),
    FOREIGN KEY (Depot_ID) REFERENCES Depot(Depot_ID) ON DELETE RESTRICT
);

-- 4. Fair_Price_Shop
CREATE TABLE Fair_Price_Shop (
    FPS_License_No VARCHAR(30) PRIMARY KEY,
    Dealer_Name VARCHAR(120) NOT NULL,
    Locality VARCHAR(100) NOT NULL,
    SubDistrict VARCHAR(80) NOT NULL,
    District VARCHAR(60) NOT NULL,
    Pincode CHAR(6) NOT NULL,
    Operating_Status ENUM('Active', 'Suspended', 'Revoked') NOT NULL DEFAULT 'Active',
    Contact_Phone VARCHAR(20) NOT NULL,
    Assigned_Quota_Cap_Quintals DECIMAL(12,2) NOT NULL CHECK (Assigned_Quota_Cap_Quintals >= 0)
);

-- 5. Transport_Vehicle
CREATE TABLE Transport_Vehicle (
    Registration_No VARCHAR(20) PRIMARY KEY,
    Vehicle_Type ENUM('Heavy Truck', 'Medium Goods Carrier', 'Light Freight Van') NOT NULL,
    Max_Load_Capacity_MT DECIMAL(10,2) NOT NULL CHECK (Max_Load_Capacity_MT > 0),
    Transporter_Company_Name VARCHAR(120) NOT NULL,
    Driver_License_No VARCHAR(30) NOT NULL,
    Fitness_Certificate_Expiry DATE NOT NULL
);

-- 6. Dispatch_Consignment
CREATE TABLE Dispatch_Consignment (
    Consignment_No VARCHAR(40) PRIMARY KEY,
    Origin_Depot_ID INT NOT NULL,
    Vehicle_Registration_No VARCHAR(20) NOT NULL,
    Destination_FPS_License_No VARCHAR(30) NOT NULL,
    Dispatch_Timestamp DATETIME NOT NULL,
    Delivered_Timestamp DATETIME NULL,
    Gross_Weight_Quintals DECIMAL(12,2) NOT NULL CHECK (Gross_Weight_Quintals > 0),
    Tare_Weight_Quintals DECIMAL(12,2) NOT NULL CHECK (Tare_Weight_Quintals >= 0),
    Transit_Status ENUM('Scheduled', 'In-Transit', 'Delivered', 'Discrepancy-Reported') NOT NULL DEFAULT 'Scheduled',
    Gate_Pass_Number VARCHAR(40) NOT NULL UNIQUE,
    Depot_Officer_Signoff VARCHAR(120) NOT NULL,
    Trip_Odometer_Start DECIMAL(12,1) NOT NULL CHECK (Trip_Odometer_Start >= 0),
    Trip_Odometer_End DECIMAL(12,1) NULL,
    Received_Condition_Status VARCHAR(40) NULL,
    Weighment_Discrepancy_KG DECIMAL(10,2) NULL,
    Dealer_Acknowledgement_Timestamp DATETIME NULL,
    CHECK (Gross_Weight_Quintals > Tare_Weight_Quintals),
    CHECK (Delivered_Timestamp IS NULL OR Delivered_Timestamp > Dispatch_Timestamp),
    CHECK (Trip_Odometer_End IS NULL OR Trip_Odometer_End >= Trip_Odometer_Start),
    FOREIGN KEY (Origin_Depot_ID) REFERENCES Depot(Depot_ID) ON DELETE RESTRICT,
    FOREIGN KEY (Vehicle_Registration_No) REFERENCES Transport_Vehicle(Registration_No) ON DELETE RESTRICT,
    FOREIGN KEY (Destination_FPS_License_No) REFERENCES Fair_Price_Shop(FPS_License_No) ON DELETE RESTRICT
);

-- 7. Ration_Card
CREATE TABLE Ration_Card (
    Card_Number CHAR(12) PRIMARY KEY,
    Head_Of_Family_Name VARCHAR(120) NOT NULL,
    Scheme_Type ENUM('AAY', 'PHH', 'Non-NFSA') NOT NULL,
    Issue_Date DATE NOT NULL,
    Card_Status ENUM('Active', 'Blocked', 'Surrendered') NOT NULL DEFAULT 'Active',
    FPS_License_No VARCHAR(30) NOT NULL,
    Assignment_Effective_Date DATE NOT NULL,
    CHECK (Card_Number REGEXP '^[A-Za-z0-9]{12}$'),
    FOREIGN KEY (FPS_License_No) REFERENCES Fair_Price_Shop(FPS_License_No) ON DELETE RESTRICT
);

-- 8. Beneficiary_Member (Weak Entity)
CREATE TABLE Beneficiary_Member (
    Card_Number CHAR(12) NOT NULL,
    Member_Seq_No SMALLINT NOT NULL,
    Full_Name VARCHAR(120) NOT NULL,
    Date_Of_Birth DATE NOT NULL,
    Gender VARCHAR(20) NOT NULL,
    Relationship_To_Head VARCHAR(50) NOT NULL,
    Aadhaar_Ref_Token VARCHAR(100) NOT NULL UNIQUE,
    PRIMARY KEY (Card_Number, Member_Seq_No),
    CHECK (Member_Seq_No > 0),
    FOREIGN KEY (Card_Number) REFERENCES Ration_Card(Card_Number) ON DELETE CASCADE
);

-- 9. Disbursement_Transaction
CREATE TABLE Disbursement_Transaction (
    Transaction_ID BIGINT AUTO_INCREMENT PRIMARY KEY,
    Card_Number CHAR(12) NOT NULL,
    FPS_License_No VARCHAR(30) NOT NULL,
    Transaction_Timestamp DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Biometric_Auth_Status ENUM('Success', 'OTP-Fallback') NOT NULL,
    Total_Amount_Charged DECIMAL(12,2) NOT NULL CHECK (Total_Amount_Charged >= 0),
    Month_Cycle CHAR(7) NOT NULL,
    POS_Terminal_Device_ID VARCHAR(80) NOT NULL,
    UNIQUE (Card_Number, Month_Cycle),
    FOREIGN KEY (Card_Number) REFERENCES Ration_Card(Card_Number) ON DELETE RESTRICT,
    FOREIGN KEY (FPS_License_No) REFERENCES Fair_Price_Shop(FPS_License_No) ON DELETE RESTRICT,
    CHECK (Month_Cycle REGEXP '^(0[1-9]|1[0-2])-[0-9]{4}$')
);

-- 10. Transaction_Item (Weak Entity)
CREATE TABLE Transaction_Item (
    Transaction_ID BIGINT NOT NULL,
    Item_Line_No SMALLINT NOT NULL,
    Commodity_Type ENUM('Rice', 'Wheat', 'Coarse Grains', 'Pulses') NOT NULL,
    Quantity_Disbursed_KG DECIMAL(10,2) NOT NULL CHECK (Quantity_Disbursed_KG > 0),
    Subsidized_Rate_Per_KG DECIMAL(8,2) NOT NULL CHECK (Subsidized_Rate_Per_KG >= 0),
    PRIMARY KEY (Transaction_ID, Item_Line_No),
    CHECK (Item_Line_No > 0),
    FOREIGN KEY (Transaction_ID) REFERENCES Disbursement_Transaction(Transaction_ID) ON DELETE CASCADE
);

-- 11. Inspector
CREATE TABLE Inspector (
    Inspector_Employee_ID VARCHAR(30) PRIMARY KEY,
    Inspector_Name VARCHAR(120) NOT NULL,
    Cadre_Rank VARCHAR(80) NOT NULL,
    Assigned_Jurisdiction_Zone VARCHAR(100) NOT NULL,
    Official_Email VARCHAR(150) NOT NULL UNIQUE,
    Phone_Number VARCHAR(20) NOT NULL
);

-- 12. Audit (M:N Associative Entity)
CREATE TABLE Audit (
    Audit_ID BIGINT AUTO_INCREMENT PRIMARY KEY,
    Inspector_Employee_ID VARCHAR(30) NOT NULL,
    FPS_License_No VARCHAR(30) NOT NULL,
    Audit_Date DATETIME NOT NULL,
    Physical_Stock_Variance_Quintals DECIMAL(12,2) NOT NULL,
    Weighing_Scale_Compliance_Flag BOOLEAN NOT NULL,
    Penalty_Imposed_Amount DECIMAL(12,2) NOT NULL DEFAULT 0.00 CHECK (Penalty_Imposed_Amount >= 0),
    Audit_Remarks TEXT NULL,
    FOREIGN KEY (Inspector_Employee_ID) REFERENCES Inspector(Inspector_Employee_ID) ON DELETE RESTRICT,
    FOREIGN KEY (FPS_License_No) REFERENCES Fair_Price_Shop(FPS_License_No) ON DELETE RESTRICT
);

-- Supporting Audit Log Table for Phase 4 Trigger 2
CREATE TABLE Batch_Stock_Audit_Log (
    Log_ID BIGINT AUTO_INCREMENT PRIMARY KEY,
    Batch_ID INT NOT NULL,
    Depot_ID INT NOT NULL,
    Commodity_Type ENUM('Rice', 'Wheat', 'Coarse Grains', 'Pulses') NOT NULL,
    Old_Remaining_Quintals DECIMAL(12,2) NOT NULL,
    New_Remaining_Quintals DECIMAL(12,2) NOT NULL,
    Change_Reason VARCHAR(60) NOT NULL,
    Logged_At DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
