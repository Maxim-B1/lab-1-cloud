CREATE DATABASE IF NOT EXISTS planetdrugsdirect;
USE planetdrugsdirect;

CREATE TABLE IF NOT EXISTS Categories (
    category_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    description TEXT
);

CREATE TABLE IF NOT EXISTS Manufacturers (
    manufacturer_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    country VARCHAR(100),
    contact_info VARCHAR(255)
);

CREATE TABLE IF NOT EXISTS Drugs_list (
    Id_drug INT AUTO_INCREMENT PRIMARY KEY,
    drug_name VARCHAR(150) NOT NULL,
    category_id INT,
    manufacturer_id INT,
    description TEXT,
    FOREIGN KEY (category_id) REFERENCES Categories(category_id) ON DELETE SET NULL,
    FOREIGN KEY (manufacturer_id) REFERENCES Manufacturers(manufacturer_id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS Ingredients (
    ingredient_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    description TEXT
);

CREATE TABLE IF NOT EXISTS Drug_Ingredients (
    drug_id INT NOT NULL,
    ingredient_id INT NOT NULL,
    amount VARCHAR(50),
    PRIMARY KEY (drug_id, ingredient_id),
    FOREIGN KEY (drug_id) REFERENCES Drugs_list(Id_drug) ON DELETE CASCADE,
    FOREIGN KEY (ingredient_id) REFERENCES Ingredients(ingredient_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS Packages (
    package_id INT AUTO_INCREMENT PRIMARY KEY,
    type VARCHAR(100) NOT NULL,
    quantity INT
);

CREATE TABLE IF NOT EXISTS Suppliers (
    supplier_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    country VARCHAR(100),
    contact_info VARCHAR(255)
);

CREATE TABLE IF NOT EXISTS Usages (
    usage_id INT AUTO_INCREMENT PRIMARY KEY,
    description TEXT NOT NULL
);

INSERT INTO Categories (name, description) VALUES 
('Analgesics', 'Pain relief medications'),
('Antibiotics', 'Bacterial infection treatments');

INSERT INTO Manufacturers (name, country, contact_info) VALUES 
('Darnitsa', 'Ukraine', 'info@darnitsa.ua'),
('Bayer', 'Germany', 'contact@bayer.com');

INSERT INTO Drugs_list (drug_name, category_id, manufacturer_id, description) VALUES 
('Citramon', 1, 1, 'Headache and fever relief'),
('Aspirin', 1, 2, 'Anti-inflammatory and pain reliever');

CREATE TABLE IF NOT EXISTS Drug_Usages (
    drug_id INT NOT NULL,
    usage_id INT NOT NULL,
    PRIMARY KEY (drug_id, usage_id),
    FOREIGN KEY (drug_id) REFERENCES Drugs_list(Id_drug) ON DELETE CASCADE,
    FOREIGN KEY (usage_id) REFERENCES Usages(usage_id) ON DELETE CASCADE
);
