--1. Pedidos entregues na janela certa, com prazo e flag de atraso
CREATE VIEW vw_pedidos_entregues AS
SELECT
    order_id,
    customer_id,
    order_purchase_timestamp,
    order_delivered_customer_date,
    order_estimated_delivery_date,
    (order_delivered_customer_date::date - order_purchase_timestamp::date) AS dias_entrega,
    (order_delivered_customer_date::date > order_estimated_delivery_date::date) AS atrasado
FROM orders
WHERE order_status = 'delivered'
  AND order_delivered_customer_date IS NOT NULL
  AND order_purchase_timestamp >= '2017-01-01'
  AND order_purchase_timestamp <  '2018-09-01';

-- 2. Uma review por pedido (a mais recente)
CREATE VIEW vw_review_por_pedido AS
SELECT order_id, review_score, review_creation_date
FROM (
    SELECT
        order_id,
        review_score,
        review_creation_date,
        ROW_NUMBER() OVER (
            PARTITION BY order_id
            ORDER BY review_answer_timestamp DESC
        ) AS rn
    FROM order_reviews
) t
WHERE rn = 1;

-- 3. Itens dos pedidos entregues, com categoria em inglês
CREATE VIEW vw_itens_entregues AS
SELECT
    i.order_id,
    i.order_item_id,
    i.product_id,
    i.seller_id,
    i.price,
    i.freight_value,
    COALESCE(t.product_category_name_english,
             p.product_category_name,
             'sem_categoria') AS categoria
FROM order_items i
JOIN vw_pedidos_entregues o ON o.order_id = i.order_id
LEFT JOIN products p ON p.product_id = i.product_id
LEFT JOIN product_category_translation t
       ON t.product_category_name = p.product_category_name;