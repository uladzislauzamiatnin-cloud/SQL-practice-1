-- FIRST QUERY: Output the number of movies in each category, sorted descending.
SELECT
    c.name AS category,
    COUNT(fc.film_id) AS count
FROM category c
LEFT JOIN film_category fc ON c.category_id = fc.category_id
GROUP BY c.category_id, c.name
ORDER BY count DESC;

-- SECOND QUERY: Output the 10 actors whose movies rented the most, sorted in descending order.
SELECT
    a.first_name,
    a.last_name,
    COUNT(r.rental_id) AS rental_count
FROM actor a
JOIN film_actor fa ON a.actor_id = fa.actor_id
JOIN inventory i ON fa.film_id = i.film_id
JOIN rental r ON i.inventory_id = r.inventory_id
GROUP BY a.actor_id, a.first_name, a.last_name
ORDER BY rental_count DESC
LIMIT 10;

-- THIRD QUERY: Output the category of movies on which the most money was spent.
SELECT
    c.name AS category,
    SUM(p.amount) AS total_spent
FROM category c
JOIN film_category fc ON c.category_id = fc.category_id
JOIN inventory i ON fc.film_id = i.film_id
JOIN rental r ON i.inventory_id = r.inventory_id
JOIN payment p ON r.rental_id = p.rental_id
GROUP BY c.category_id, c.name
ORDER BY total_spent DESC
FETCH FIRST 1 ROW WITH TIES; 

-- FOURTH QUERY: Print the names of movies that are not in the inventory. Write a query without using the IN operator.
SELECT
    f.title AS film
FROM film f
LEFT JOIN inventory i ON f.film_id = i.film_id
WHERE i.film_id IS NULL;

-- FIFTH QUERY: Output the top 3 actors who have appeared the most in movies in the “Children” category. If several actors have the same number of movies, output all of them.
SELECT
    a.first_name, 
    a.last_name,
    COUNT(fa.film_id) AS film_count
FROM actor a
JOIN film_actor fa ON a.actor_id = fa.actor_id
JOIN film_category fc ON fa.film_id = fc.film_id
JOIN category c ON fc.category_id = c.category_id
WHERE c.name = 'Children'
GROUP BY a.actor_id, a.first_name, a.last_name
ORDER BY film_count DESC
FETCH FIRST 3 ROWS WITH TIES;

-- SIXTH QUERY: Output cities with the number of active and inactive customers (active - customer.active = 1). Sort by the number of inactive customers in descending order.
SELECT
    ci.city,
    COUNT(cu.customer_id) FILTER (WHERE cu.active = 1) AS active_customer,
    COUNT(cu.customer_id) FILTER (WHERE cu.active = 0) AS inactive_customer
FROM city ci
LEFT JOIN address a ON ci.city_id = a.city_id
LEFT JOIN customer cu ON a.address_id = cu.address_id
GROUP BY ci.city_id, ci.city
ORDER BY inactive_customer DESC;

-- SEVENTH QUERY: Output the category of movies that have the highest number of total rental hours in the city (customer.address_id in this city) and that start with the letter “a”. Do the same for cities that have a “-” in them. Write everything in one query.
WITH rental_hours AS (
    SELECT
        c.category_id,
        c.name AS category,
        ci.city,
        EXTRACT(EPOCH FROM (r.return_date - r.rental_date)) / 3600 AS hours
    FROM category c
    JOIN film_category fc ON c.category_id = fc.category_id
    JOIN inventory i ON fc.film_id = i.film_id
    JOIN rental r ON i.inventory_id = r.inventory_id
    JOIN customer cu ON r.customer_id = cu.customer_id
    JOIN address a ON cu.address_id = a.address_id
    JOIN city ci ON a.city_id = ci.city_id
    WHERE r.return_date IS NOT NULL
        AND (ci.city ILIKE 'a%' OR ci.city LIKE '%-%')
),
city_groups AS (
    (
        SELECT
            'Cities starting with A' AS city_group,
            category,
            SUM(hours) AS total_hours
        FROM rental_hours
        WHERE city ILIKE 'a%'
        GROUP BY category_id, category
        ORDER BY total_hours DESC
        FETCH FIRST 1 ROW WITH TIES
    )
    UNION ALL
    (
        SELECT
            'Cities with -' AS city_group,
            category,
            SUM(hours) AS total_hours
        FROM rental_hours
        WHERE city LIKE '%-%'
        GROUP BY category_id, category
        ORDER BY total_hours DESC
        FETCH FIRST 1 ROW WITH TIES
    )   
)
SELECT
    city_group,
    category,
    ROUND(total_hours, 2) AS total_hours
FROM city_groups;