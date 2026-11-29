-- =====================================================
-- Reset demo account passwords
-- All three seeded accounts use the password: Demo@1234
--   admin@shopsphere.com     (ADMIN)
--   customer@shopsphere.com  (CUSTOMER)
--   priya@shopsphere.com     (CUSTOMER)
-- =====================================================

UPDATE auth_info
SET password_hash = '$2a$10$4isXBWX7qsc.Aho3qfLxPODgvdjpzAgARxVknPaZktaetgGILcB1S'
WHERE user_id IN (
    SELECT user_id FROM users
    WHERE email IN ('admin@shopsphere.com', 'customer@shopsphere.com', 'priya@shopsphere.com')
);
