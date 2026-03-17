
--change over time trands
select 
year(order_date) as order_year,
month(order_date) as order_month,
sum(sales_amount) as total_sales,
count(distinct customer_key) as total_customers,
sum(quanity) as total_quantity
from gold.fact_sales
where order_date is not null
group by year(order_date),month(order_date)
order by order_year,order_month


select 
DATETRUNC(month,order_date) as order_month,
sum(sales_amount) as total_sales,
count(distinct customer_key) as total_customers,
sum(quanity) as total_quantity
from gold.fact_sales
where order_date is not null
group by DATETRUNC(month,order_date)
order by order_month





--cumulative analysis
--calculate the total sales per month and the running total of sales over time

select
order_date,
total_sales,
sum(total_sales) over(order by order_date) as running_total_sales,
avg_price,
avg(avg_price) over(order by order_date) as moving_average_price
from(
	select
	datetrunc(month,order_date) as order_date,
	sum(sales_amount) as total_sales,
	avg(price) as avg_price
	from gold.fact_sales
	where order_date is not null
	group by DATETRUNC(month,order_date)
	order by order_date
) t


--performance analysis
/* analyze the yearly performance of products by
comparing each product's sales to both its average sales performance
and the pervious year's sales 
*/

with yearly_product_sales as
(select
	year(f.order_date) as order_year,
	p.product_name,
	sum(f.sales_amount) as current_sales
from gold.fact_sales f
left join gold.dim_products p
on f.product_key = p.product_key
where order_date is not null
group by year(f.order_date),p.product_name
)

select 
	order_year,
	product_name,
	current_sales,
	lag(current_sales) over(partition by product_name order by order_year) as py_sales,
	current_sales - lag(current_sales) over(partition by product_name order by order_year) as diff_py,
	avg(current_sales) over(partition by product_name) avg_sales,
	current_sales - avg(current_sales) over(partition by product_name) diff_avg,
	case when current_sales - avg(current_sales) over(partition by product_name) > 0 
			then 'Above Avg'
		 when current_sales - avg(current_sales) over(partition by product_name) < 0
			then 'Below Avg'
		 else 'Avg'
	end avg_change
from yearly_product_sales
order by product_name, order_year


--which categories contribute the most to overall sales

with category_sales as(
select
category,
sum(sales_amount) total_sales
from gold.fact_sales f
left join gold.dim_products p
on p.product_key = f.product_key
group by category
)

select 
	category,
	total_sales,
	sum(total_sales) over() overall_sales,
	concat(round((cast(total_sales as float)/sum(total_sales) over()) * 100,2), '%') as percentage_of_total
from category_sales
order by percentage_of_total desc


/* group customer into three segments based on their speding behavior:
	- VIP: Customer with at least 12 months of history and spending more than 5000.
	- Regular: Customer with at least 12 months of history but spending 5000 or less.
	- New: Customers with a lifespan less than 12 months
	and find the total number of customer by each group
	*/

select * from gold.fact_sales;


with customer_spending as (select
	c.customer_key,
	sum(f.sales_amount) as total_spending,
	min(order_date) as first_order,
	max(order_date) as last_order,
	datediff(month,min(order_date),max(order_date)) as lifespan
from gold.fact_sales f
left join gold.dim_customers c
on f.customer_key = c.customer_key
group by c.customer_key)



select 
status,
count(*) as total_customer
from
(select
customer_key,
total_spending,
lifespan,
case
	when total_spending > 5000 and lifespan >= 12
		then 'VIP'
	when total_spending <= 5000 and lifespan >= 12
		then 'Regular'
	else 'New'
end as status
from customer_spending) t
group by status
