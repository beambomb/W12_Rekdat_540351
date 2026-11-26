-- A "singular" test: any row returned = test FAILS.
select *
from {{ ref('mart_top5_products_per_category') }}
where category_rank < 1
   or category_rank > 5
