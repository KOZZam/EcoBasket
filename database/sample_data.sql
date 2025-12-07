-- Sample data for EcoBasket database
-- This file contains example data for testing and development

-- Sample users for testing
INSERT OR IGNORE INTO users (first_name, last_name, email, street, city, region, country, birth_date, impact) VALUES
('Alice', 'Johnson', 'alice.johnson@example.com', '123 Main St', 'San Francisco', 'California', 'USA', '1990-05-15', 0),
('Bob', 'Smith', 'bob.smith@example.com', '456 Oak Ave', 'New York', 'New York', 'USA', '1985-08-22', 0),
('Emma', 'Williams', 'emma.williams@example.com', '789 Pine Rd', 'London', 'Greater London', 'UK', '1992-03-10', 0),
('David', 'Brown', 'david.brown@example.com', '321 Elm St', 'Toronto', 'Ontario', 'Canada', '1988-11-30', 0),
('Sarah', 'Davis', 'sarah.davis@example.com', '654 Maple Dr', 'Sydney', 'New South Wales', 'Australia', '1995-07-04', 0);

-- Sample manufacturers
INSERT OR IGNORE INTO manufacturers (manufacturer_name, manufacturer_country) VALUES
('EcoBrand Inc', 'USA'),
('Green Products Ltd', 'Germany'),
('Sustainable Goods Co', 'Sweden'),
('Organic Essentials', 'France'),
('Natural Foods Corp', 'Canada');

-- Sample products
INSERT OR IGNORE INTO products (product_name, bar_code, volume, prod_made_of, product_label, packaging_material, product_emissions, cat_name, manufacturer_id) VALUES
('Organic Milk', '1234567890123', '1L', 'Organic cow milk', 'Organic, Fair Trade', 'Cardboard', 1.2, 'Dairy', 4),
('Conventional Milk', '1234567890124', '1L', 'Cow milk', NULL, 'Plastic', 2.5, 'Dairy', 1),
('Eco-Friendly Shampoo', '1234567890125', '250ml', 'Natural ingredients, no sulfates', 'Organic, Cruelty-Free', 'Recycled plastic', 0.8, 'Personal Care', 2),
('Regular Shampoo', '1234567890126', '250ml', 'Synthetic ingredients', NULL, 'Plastic', 1.5, 'Personal Care', 1),
('Bamboo Toothbrush', '1234567890127', '1 unit', 'Bamboo, nylon bristles', 'Biodegradable', 'Cardboard', 0.3, 'Personal Care', 3),
('Plastic Toothbrush', '1234567890128', '1 unit', 'Plastic', NULL, 'Plastic', 0.9, 'Personal Care', 1),
('Reusable Water Bottle', '1234567890129', '500ml', 'Stainless steel', 'BPA-Free', 'None', 0.5, 'Drinkware', 3),
('Plastic Water Bottle', '1234567890130', '500ml', 'PET plastic', NULL, 'Plastic', 1.8, 'Drinkware', 1);

-- Sample sustainable alternatives
INSERT OR IGNORE INTO sustainable_alternatives (original_product_id, alternative_product_id, emissions_reduction) VALUES
(2, 1, 1.3),  -- Conventional Milk -> Organic Milk (saves 1.3 kg CO2)
(4, 3, 0.7),  -- Regular Shampoo -> Eco-Friendly Shampoo (saves 0.7 kg CO2)
(6, 5, 0.6),  -- Plastic Toothbrush -> Bamboo Toothbrush (saves 0.6 kg CO2)
(8, 7, 1.3);  -- Plastic Water Bottle -> Reusable Water Bottle (saves 1.3 kg CO2)




