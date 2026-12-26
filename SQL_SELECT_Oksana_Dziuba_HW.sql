/*
SQL SELECT homework, dvdrental database

First I looked at the schema. Transactions are in rental and payment. Tables like film, actor, category,
customer, staff, store, address and language are more like reference data. film_actor and film_category
connect two tables, and inventory also helps to connect because it knows which film the disc is
and in which store it is.

Few things that are the same for all tasks. I group actors by actor_id because two actors can have
the same name. I compare category names in lower case just to be safe. And where I need top 3 or top 5
I add one more column to ORDER BY, because without it the order can be different when values are equal.
*/


-- PART 1

/*
Task 1
The marketing team needs a list of animation movies between 2017 and 2019 to promote family-friendly content
in an upcoming season in stores. Show all animation movies released during this period with rate more than 1,
sorted alphabetically

I understood rate as rental_rate, because rating is about age and we can't compare it with 1.
Years 2017 and 2019 are both included. Sorting is by title.
I used INNER JOIN, so films without category are not in the result, but we don't need them here.
LEFT JOIN would give the same because of the condition on category in WHERE.
*/

-- CTE
WITH animation_category AS (
    SELECT category_id
    FROM public.category
    WHERE LOWER(name) = 'animation'
),
animation_films AS (
    SELECT fc.film_id
    FROM public.film_category fc
    INNER JOIN animation_category ac ON ac.category_id = fc.category_id
)
SELECT
    f.title,
    f.release_year,
    f.rental_rate
FROM public.film f
INNER JOIN animation_films af ON af.film_id = f.film_id
WHERE f.release_year BETWEEN 2017 AND 2019
    AND f.rental_rate > 1
ORDER BY f.title;

-- Subquery
SELECT
    f.title,
    f.release_year,
    f.rental_rate
FROM public.film f
WHERE f.film_id IN (
        SELECT fc.film_id
        FROM public.film_category fc
        WHERE fc.category_id IN (
            SELECT c.category_id
            FROM public.category c
            WHERE LOWER(c.name) = 'animation'
        )
    )
    AND f.release_year >= 2017
    AND f.release_year <= 2019
    AND f.rental_rate > 1
ORDER BY f.title;

-- JOIN
SELECT
    f.title,
    f.release_year,
    f.rental_rate
FROM public.film f
INNER JOIN public.film_category fc ON fc.film_id = f.film_id
INNER JOIN public.category c ON c.category_id = fc.category_id
WHERE LOWER(c.name) = 'animation'
    AND f.release_year BETWEEN 2017 AND 2019
    AND f.rental_rate > 1
ORDER BY f.title;

/*
CTE is easy to read but for this small task it's too long. Subquery is okay too, but you need to read it
from the inside, and I can't show category name in the result if somebody asks for it. JOIN is the shortest.
With joins we should be careful about duplicates, but here one film can't have the same category twice.
For production I would take JOIN, it is simple and everybody will understand it.
*/


/*
Task 2
The finance department requires a report on store performance to assess profitability and plan resource allocation
for stores after March 2017. Calculate the revenue earned by each rental store after March 2017 (since April)
(include columns: address and address2 – as one column, revenue)

Revenue is a sum of amount from payment. I count from the 1st of April 2017 and there is no end date,
because the task doesn't say about it. I take the store from inventory and not from staff,
because employee can work in different stores.
address2 can be empty or NULL, so I used CONCAT_WS with NULLIF, then there is no extra comma in the end.
INNER JOIN shows only stores which had payments in this period. If we want to see also stores with zero
we need to start from store and use LEFT JOIN.
*/

-- CTE
WITH payments_after_march AS (
    SELECT
        p.amount,
        i.store_id
    FROM public.payment p
    INNER JOIN public.rental r ON r.rental_id = p.rental_id
    INNER JOIN public.inventory i ON i.inventory_id = r.inventory_id
    WHERE p.payment_date >= '2017-04-01'
),
store_revenue AS (
    SELECT
        store_id,
        SUM(amount) AS revenue
    FROM payments_after_march
    GROUP BY store_id
)
SELECT
    CONCAT_WS(', ', a.address, NULLIF(a.address2, '')) AS full_address,
    sr.revenue
FROM store_revenue sr
INNER JOIN public.store s ON s.store_id = sr.store_id
INNER JOIN public.address a ON a.address_id = s.address_id
ORDER BY sr.revenue DESC;

-- Subquery
SELECT
    CONCAT_WS(', ', a.address, NULLIF(a.address2, '')) AS full_address,
    (
        SELECT SUM(p.amount)
        FROM public.payment p
        INNER JOIN public.rental r ON r.rental_id = p.rental_id
        INNER JOIN public.inventory i ON i.inventory_id = r.inventory_id
        WHERE i.store_id = s.store_id
            AND p.payment_date >= '2017-04-01'
    ) AS revenue
FROM public.store s
INNER JOIN public.address a ON a.address_id = s.address_id
ORDER BY revenue DESC;

-- JOIN
SELECT
    CONCAT_WS(', ', a.address, NULLIF(a.address2, '')) AS full_address,
    SUM(p.amount) AS revenue
FROM public.payment p
INNER JOIN public.rental r ON r.rental_id = p.rental_id
INNER JOIN public.inventory i ON i.inventory_id = r.inventory_id
INNER JOIN public.store s ON s.store_id = i.store_id
INNER JOIN public.address a ON a.address_id = s.address_id
WHERE p.payment_date >= '2017-04-01'
GROUP BY
    s.store_id,
    a.address,
    a.address2
ORDER BY revenue DESC;

/*
In CTE we first take payments, then count the money and only after that add address, so it's easy to follow.
Subquery counts the sum again for every store. With few stores it's not a problem but with many of them
it will be slow. Also it would show NULL for a store without payments. JOIN is short but in GROUP BY
I had to write address columns too, not only the store.
I would choose CTE for production because it's easier to check and to add something later.
*/


/*
Task 3
The marketing department in our stores aims to identify the most successful actors since 2015 to boost customer
interest in their films. Show top-5 actors by number of movies (released since 2015) they took part in
(columns: first_name, last_name, number_of_movies, sorted by number_of_movies in descending order)

2015 is included.If some actors have the same number of movies they are sorted by last name and first name.
With INNER JOIN actors who had no films since 2015 disappear, and it's fine because they can't be in top.
*/

-- CTE
WITH new_films AS (
    SELECT film_id
    FROM public.film
    WHERE release_year >= 2015
),
actor_movies AS (
    SELECT
        fa.actor_id,
        COUNT(*) AS number_of_movies
    FROM public.film_actor fa
    INNER JOIN new_films nf ON nf.film_id = fa.film_id
    GROUP BY fa.actor_id
)
SELECT
    a.first_name,
    a.last_name,
    am.number_of_movies
FROM actor_movies am
INNER JOIN public.actor a ON a.actor_id = am.actor_id
ORDER BY
    am.number_of_movies DESC,
    a.last_name,
    a.first_name,
    a.actor_id
LIMIT 5;

-- Subquery
SELECT
    a.first_name,
    a.last_name,
    (
        SELECT COUNT(*)
        FROM public.film_actor fa
        WHERE fa.actor_id = a.actor_id
            AND fa.film_id IN (
                SELECT f.film_id
                FROM public.film f
                WHERE f.release_year >= 2015
            )
    ) AS number_of_movies
FROM public.actor a
ORDER BY
    number_of_movies DESC,
    a.last_name,
    a.first_name,
    a.actor_id
LIMIT 5;

-- JOIN
SELECT
    a.first_name,
    a.last_name,
    COUNT(f.film_id) AS number_of_movies
FROM public.actor a
INNER JOIN public.film_actor fa ON fa.actor_id = a.actor_id
INNER JOIN public.film f ON f.film_id = fa.film_id
WHERE f.release_year >= 2015
GROUP BY
    a.actor_id,
    a.first_name,
    a.last_name
ORDER BY
    number_of_movies DESC,
    a.last_name,
    a.first_name,
    a.actor_id
LIMIT 5;

/*
CTE is clear but a bit long for this. In the subquery version I don't need GROUP BY, but the count works
for each actor separately, so on big table it will be slower. JOIN is short and all is in one place.
For production I would use JOIN here.
*/


/*
Task 4
The marketing team needs to track the production trends of Drama, Travel, and Documentary films to inform
genre-specific marketing strategies. Show number of Drama, Travel, Documentary per year (include columns:
release_year, number_of_drama_movies, number_of_travel_movies, number_of_documentary_movies), sorted by
release year in descending order. Dealing with NULL values is encouraged)

I show all years which are in film table. If there was no movie of some genre in this year I want to see 0
and not NULL. Films without release_year are skipped.
Here LEFT JOIN is important. If I use INNER JOIN, years without these genres will be lost.
Also in the JOIN version the condition about genre must be in ON. When it is in WHERE,
rows with NULL are removed and LEFT JOIN works the same as INNER.
*/

-- CTE
WITH years AS (
    SELECT DISTINCT release_year
    FROM public.film
    WHERE release_year IS NOT NULL
),
drama AS (
    SELECT
        f.release_year,
        COUNT(*) AS movies
    FROM public.film f
    INNER JOIN public.film_category fc ON fc.film_id = f.film_id
    INNER JOIN public.category c ON c.category_id = fc.category_id
    WHERE LOWER(c.name) = 'drama'
    GROUP BY f.release_year
),
travel AS (
    SELECT
        f.release_year,
        COUNT(*) AS movies
    FROM public.film f
    INNER JOIN public.film_category fc ON fc.film_id = f.film_id
    INNER JOIN public.category c ON c.category_id = fc.category_id
    WHERE LOWER(c.name) = 'travel'
    GROUP BY f.release_year
),
documentary AS (
    SELECT
        f.release_year,
        COUNT(*) AS movies
    FROM public.film f
    INNER JOIN public.film_category fc ON fc.film_id = f.film_id
    INNER JOIN public.category c ON c.category_id = fc.category_id
    WHERE LOWER(c.name) = 'documentary'
    GROUP BY f.release_year
)
SELECT
    y.release_year,
    COALESCE(d.movies, 0) AS number_of_drama_movies,
    COALESCE(t.movies, 0) AS number_of_travel_movies,
    COALESCE(doc.movies, 0) AS number_of_documentary_movies
FROM years y
LEFT JOIN drama d ON d.release_year = y.release_year
LEFT JOIN travel t ON t.release_year = y.release_year
LEFT JOIN documentary doc ON doc.release_year = y.release_year
ORDER BY y.release_year DESC;

-- Subquery
SELECT
    y.release_year,
    (
        SELECT COUNT(*)
        FROM public.film f
        INNER JOIN public.film_category fc ON fc.film_id = f.film_id
        INNER JOIN public.category c ON c.category_id = fc.category_id
        WHERE f.release_year = y.release_year
            AND LOWER(c.name) = 'drama'
    ) AS number_of_drama_movies,
    (
        SELECT COUNT(*)
        FROM public.film f
        INNER JOIN public.film_category fc ON fc.film_id = f.film_id
        INNER JOIN public.category c ON c.category_id = fc.category_id
        WHERE f.release_year = y.release_year
            AND LOWER(c.name) = 'travel'
    ) AS number_of_travel_movies,
    (
        SELECT COUNT(*)
        FROM public.film f
        INNER JOIN public.film_category fc ON fc.film_id = f.film_id
        INNER JOIN public.category c ON c.category_id = fc.category_id
        WHERE f.release_year = y.release_year
            AND LOWER(c.name) = 'documentary'
    ) AS number_of_documentary_movies
FROM (
    SELECT DISTINCT release_year
    FROM public.film
    WHERE release_year IS NOT NULL
) y
ORDER BY y.release_year DESC;

-- JOIN
SELECT
    f.release_year,
    COUNT(CASE WHEN LOWER(c.name) = 'drama' THEN 1 END) AS number_of_drama_movies,
    COUNT(CASE WHEN LOWER(c.name) = 'travel' THEN 1 END) AS number_of_travel_movies,
    COUNT(CASE WHEN LOWER(c.name) = 'documentary' THEN 1 END) AS number_of_documentary_movies
FROM public.film f
LEFT JOIN public.film_category fc ON fc.film_id = f.film_id
LEFT JOIN public.category c
    ON c.category_id = fc.category_id
    AND LOWER(c.name) IN ('drama', 'travel', 'documentary')
WHERE f.release_year IS NOT NULL
GROUP BY f.release_year
ORDER BY f.release_year DESC;

/*
CTE is long because I wrote almost the same code three times, but every part is easy to check alone.
Subquery has the same problem with repeating and also it counts everything again for each year, so it's the slowest.
JOIN with CASE reads the tables only one time, and if we need new genre we just add one line.
I would definitely use the last one in production.
*/


-- PART 2

/*
Task 1
The HR department aims to reward top-performing employees in 2017 with bonuses to recognize their contribution
to stores revenue. Show which three employees generated the most revenue in 2017?

Assumptions:
staff could work in several stores in a year, please indicate which store the staff worked in (the last one);
if staff processed the payment then he works in the same store;
take into account only payment_date

For me the last store is the store from the last payment of this employee in 2017. I find it through rental
and inventory. I didn't use store_id from staff because there is only one store and we don't see
if it was changed during the year. If two last payments have the same time I take the one with bigger payment_id.
Revenue is for the whole year from all stores, not only from the last one.
INNER JOIN leaves only employees who had payments in 2017, others are not interesting for us here.
*/

-- CTE
WITH payments_2017 AS (
    SELECT
        p.payment_id,
        p.staff_id,
        p.amount,
        p.payment_date,
        i.store_id
    FROM public.payment p
    INNER JOIN public.rental r ON r.rental_id = p.rental_id
    INNER JOIN public.inventory i ON i.inventory_id = r.inventory_id
    WHERE p.payment_date >= '2017-01-01'
        AND p.payment_date < '2018-01-01'
),
staff_revenue AS (
    SELECT
        staff_id,
        SUM(amount) AS revenue
    FROM payments_2017
    GROUP BY staff_id
),
last_date AS (
    SELECT
        staff_id,
        MAX(payment_date) AS last_payment_date
    FROM payments_2017
    GROUP BY staff_id
),
last_payment AS (
    SELECT
        p.staff_id,
        MAX(p.payment_id) AS last_payment_id
    FROM payments_2017 p
    INNER JOIN last_date ld
        ON ld.staff_id = p.staff_id
        AND ld.last_payment_date = p.payment_date
    GROUP BY p.staff_id
)
SELECT
    s.first_name,
    s.last_name,
    p.store_id AS last_store_id,
    sr.revenue
FROM staff_revenue sr
INNER JOIN public.staff s ON s.staff_id = sr.staff_id
INNER JOIN last_payment lp ON lp.staff_id = sr.staff_id
INNER JOIN payments_2017 p
    ON p.payment_id = lp.last_payment_id
    AND p.staff_id = lp.staff_id
ORDER BY
    sr.revenue DESC,
    s.staff_id
LIMIT 3;

-- Subquery
SELECT
    s.first_name,
    s.last_name,
    (
        SELECT i.store_id
        FROM public.payment p
        INNER JOIN public.rental r ON r.rental_id = p.rental_id
        INNER JOIN public.inventory i ON i.inventory_id = r.inventory_id
        WHERE p.staff_id = s.staff_id
            AND p.payment_date >= '2017-01-01'
            AND p.payment_date < '2018-01-01'
        ORDER BY
            p.payment_date DESC,
            p.payment_id DESC
        LIMIT 1
    ) AS last_store_id,
    sr.revenue
FROM public.staff s
INNER JOIN (
    SELECT
        staff_id,
        SUM(amount) AS revenue
    FROM public.payment
    WHERE payment_date >= '2017-01-01'
        AND payment_date < '2018-01-01'
    GROUP BY staff_id
) sr ON sr.staff_id = s.staff_id
ORDER BY
    sr.revenue DESC,
    s.staff_id
LIMIT 3;

-- JOIN
SELECT
    s.first_name,
    s.last_name,
    (ARRAY_AGG(i.store_id ORDER BY p.payment_date DESC, p.payment_id DESC))[1] AS last_store_id,
    SUM(p.amount) AS revenue
FROM public.staff s
INNER JOIN public.payment p ON p.staff_id = s.staff_id
INNER JOIN public.rental r ON r.rental_id = p.rental_id
INNER JOIN public.inventory i ON i.inventory_id = r.inventory_id
WHERE p.payment_date >= '2017-01-01'
    AND p.payment_date < '2018-01-01'
GROUP BY
    s.staff_id,
    s.first_name,
    s.last_name
ORDER BY
    revenue DESC,
    s.staff_id
LIMIT 3;

/*
CTE is the longest here but I can run every step separately and see if it's correct. Also dates are written only once.
Subquery is more simple to understand, we just take the last payment and look at its store. The minus is that
dates are repeated two times and it's easy to forget to change one of them. JOIN is short, but array syntax
is only for PostgreSQL and it makes a big array only to take one element.
I would use CTE in production, because it's about bonuses and it's better when every step can be checked.
*/


/*
Task 2
The management team wants to identify the most popular movies and their target audience age groups to optimize
marketing efforts. Show which 5 movies were rented more than others (number of rentals), and what's the expected age
of the audience for these movies? To determine expected age please use 'Motion Picture Association film rating system'

I count all rentals of all copies of the film in all stores for all time. Age is from rating column.
G is for everyone, PG means that parents should decide, PG-13 is not recommended for kids under 13,
R is under 17 only with parent or other adult, and NC-17 is only for 18 and older.
Some movies can have the same number of rentals, so I sort them by title and show only 5.
INNER JOIN removes films which were never rented or don't have copies, but they can't be in top 5 anyway.
*/

-- CTE
WITH film_rentals AS (
    SELECT
        i.film_id,
        COUNT(*) AS number_of_rentals
    FROM public.rental r
    INNER JOIN public.inventory i ON i.inventory_id = r.inventory_id
    GROUP BY i.film_id
),
top_films AS (
    SELECT
        f.title,
        f.rating,
        fr.number_of_rentals
    FROM film_rentals fr
    INNER JOIN public.film f ON f.film_id = fr.film_id
    ORDER BY
        fr.number_of_rentals DESC,
        f.title
    LIMIT 5
)
SELECT
    title,
    number_of_rentals,
    rating,
    CASE
        WHEN rating = 'G' THEN 'all ages'
        WHEN rating = 'PG' THEN 'all ages, parental guidance suggested'
        WHEN rating = 'PG-13' THEN '13+'
        WHEN rating = 'R' THEN '17+ or with an adult'
        WHEN rating = 'NC-17' THEN '18+'
        ELSE 'unknown'
    END AS expected_age
FROM top_films
ORDER BY
    number_of_rentals DESC,
    title;

-- Subquery
SELECT
    f.title,
    (
        SELECT COUNT(*)
        FROM public.rental r
        WHERE r.inventory_id IN (
            SELECT i.inventory_id
            FROM public.inventory i
            WHERE i.film_id = f.film_id
        )
    ) AS number_of_rentals,
    f.rating,
    CASE
        WHEN f.rating = 'G' THEN 'all ages'
        WHEN f.rating = 'PG' THEN 'all ages, parental guidance suggested'
        WHEN f.rating = 'PG-13' THEN '13+'
        WHEN f.rating = 'R' THEN '17+ or with an adult'
        WHEN f.rating = 'NC-17' THEN '18+'
        ELSE 'unknown'
    END AS expected_age
FROM public.film f
ORDER BY
    number_of_rentals DESC,
    f.title
LIMIT 5;

-- JOIN
SELECT
    f.title,
    COUNT(r.rental_id) AS number_of_rentals,
    f.rating,
    CASE
        WHEN f.rating = 'G' THEN 'all ages'
        WHEN f.rating = 'PG' THEN 'all ages, parental guidance suggested'
        WHEN f.rating = 'PG-13' THEN '13+'
        WHEN f.rating = 'R' THEN '17+ or with an adult'
        WHEN f.rating = 'NC-17' THEN '18+'
        ELSE 'unknown'
    END AS expected_age
FROM public.film f
INNER JOIN public.inventory i ON i.film_id = f.film_id
INNER JOIN public.rental r ON r.inventory_id = i.inventory_id
GROUP BY
    f.film_id,
    f.title,
    f.rating
ORDER BY
    number_of_rentals DESC,
    f.title
LIMIT 5;

/*
In CTE counting and ages are in different parts, so it's comfortable to read. Subquery is much slower than others
because it counts rentals for every film one by one. JOIN is fast and short, but every new column from film
should be added to GROUP BY too.
I think JOIN is enough for production here, the query is not so big.
*/


-- PART 3

/*
Which actors/actresses didn't act for a longer period of time than the others?
The stores' marketing team wants to analyze actors' inactivity periods to select those with notable career breaks
for targeted promotional campaigns, highlighting their comebacks or consistent appearances to engage customers
with nostalgic or reliable film stars

V1: gap between the latest release_year and current year per each actor;

We have only year of release, so the gap is in years. I show all actors and the longest break is on the top.
So marketing can see people with long break and also those who are active now. Current year is from CURRENT_DATE,
it means next year the numbers will be different.
With INNER JOIN actors without any films are not shown because we can't calculate the gap for them.
With LEFT JOIN they would be there with NULL.
*/

-- CTE
WITH last_films AS (
    SELECT
        fa.actor_id,
        MAX(f.release_year) AS last_year
    FROM public.film_actor fa
    INNER JOIN public.film f ON f.film_id = fa.film_id
    GROUP BY fa.actor_id
)
SELECT
    a.first_name,
    a.last_name,
    lf.last_year,
    EXTRACT(YEAR FROM CURRENT_DATE) - lf.last_year AS gap_years
FROM public.actor a
INNER JOIN last_films lf ON lf.actor_id = a.actor_id
ORDER BY
    gap_years DESC,
    a.last_name,
    a.first_name,
    a.actor_id;

-- Subquery
SELECT
    t.first_name,
    t.last_name,
    t.last_year,
    EXTRACT(YEAR FROM CURRENT_DATE) - t.last_year AS gap_years
FROM (
    SELECT
        a.actor_id,
        a.first_name,
        a.last_name,
        (
            SELECT MAX(f.release_year)
            FROM public.film f
            INNER JOIN public.film_actor fa ON fa.film_id = f.film_id
            WHERE fa.actor_id = a.actor_id
        ) AS last_year
    FROM public.actor a
) t
WHERE t.last_year IS NOT NULL
ORDER BY
    gap_years DESC,
    t.last_name,
    t.first_name,
    t.actor_id;

-- JOIN
SELECT
    a.first_name,
    a.last_name,
    MAX(f.release_year) AS last_year,
    EXTRACT(YEAR FROM CURRENT_DATE) - MAX(f.release_year) AS gap_years
FROM public.actor a
INNER JOIN public.film_actor fa ON fa.actor_id = a.actor_id
INNER JOIN public.film f ON f.film_id = fa.film_id
GROUP BY
    a.actor_id,
    a.first_name,
    a.last_name
ORDER BY
    gap_years DESC,
    a.last_name,
    a.first_name,
    a.actor_id;

/*
CTE is good to read, but the task is easy so maybe it's not necessary. Subquery looks for the last year
for every actor separately, and there are two levels, so it's harder to read. JOIN is the shortest,
only MAX is written twice.
For production I would take JOIN.
*/


/*
V2: gaps between sequential films per each actor;

For each film I look for the next year when this actor had a film, and the difference is a gap. Then I take
the biggest gap for each actor, because the question is who didn't act longer than others.
If actor had few films in the same year it's not a break, so I search only for years which are bigger.
Actors with films only in one year are not in the result because there is nothing to compare.
INNER JOIN with later films removes the last film of actor because it has no next one.
*/

-- CTE
WITH actor_films AS (
    SELECT
        fa.actor_id,
        f.release_year
    FROM public.film_actor fa
    INNER JOIN public.film f ON f.film_id = fa.film_id
),
next_films AS (
    SELECT
        af1.actor_id,
        af1.release_year,
        MIN(af2.release_year) AS next_year
    FROM actor_films af1
    INNER JOIN actor_films af2
        ON af2.actor_id = af1.actor_id
        AND af2.release_year > af1.release_year
    GROUP BY
        af1.actor_id,
        af1.release_year
),
gaps AS (
    SELECT
        actor_id,
        MAX(next_year - release_year) AS longest_gap
    FROM next_films
    GROUP BY actor_id
)
SELECT
    a.first_name,
    a.last_name,
    g.longest_gap
FROM gaps g
INNER JOIN public.actor a ON a.actor_id = g.actor_id
ORDER BY
    g.longest_gap DESC,
    a.last_name,
    a.first_name,
    a.actor_id;

-- Subquery
SELECT
    a.first_name,
    a.last_name,
    MAX(t.next_year - t.release_year) AS longest_gap
FROM public.actor a
INNER JOIN (
    SELECT
        fa.actor_id,
        f.release_year,
        (
            SELECT MIN(f2.release_year)
            FROM public.film_actor fa2
            INNER JOIN public.film f2 ON f2.film_id = fa2.film_id
            WHERE fa2.actor_id = fa.actor_id
                AND f2.release_year > f.release_year
        ) AS next_year
    FROM public.film_actor fa
    INNER JOIN public.film f ON f.film_id = fa.film_id
) t ON t.actor_id = a.actor_id
WHERE t.next_year IS NOT NULL
GROUP BY
    a.actor_id,
    a.first_name,
    a.last_name
ORDER BY
    longest_gap DESC,
    a.last_name,
    a.first_name,
    a.actor_id;

-- JOIN
-- f1 is a film, f2 is some later film and f3 is a film between them
SELECT
    a.first_name,
    a.last_name,
    MAX(f2.release_year - f1.release_year) AS longest_gap
FROM public.actor a
INNER JOIN public.film_actor fa1 ON fa1.actor_id = a.actor_id
INNER JOIN public.film f1 ON f1.film_id = fa1.film_id
INNER JOIN public.film_actor fa2 ON fa2.actor_id = a.actor_id
INNER JOIN public.film f2
    ON f2.film_id = fa2.film_id
    AND f2.release_year > f1.release_year
LEFT JOIN (
    public.film_actor fa3
    INNER JOIN public.film f3 ON f3.film_id = fa3.film_id
)
    ON fa3.actor_id = a.actor_id
    AND f3.release_year > f1.release_year
    AND f3.release_year < f2.release_year
WHERE f3.film_id IS NULL
GROUP BY
    a.actor_id,
    a.first_name,
    a.last_name
ORDER BY
    longest_gap DESC,
    a.last_name,
    a.first_name,
    a.actor_id;

/*
CTE goes step by step, first years, then next year, then the biggest gap. Subquery has clear idea
but it searches the next year again for every film of every actor, so it's the slowest one.
JOIN was the hardest for understanding, because LEFT JOIN with IS NULL is not so obvious.
It also compares a lot of films with each other.
From these three I would use CTE.
*/
