-- =====================================================
-- ANÁLISES - Olist E-commerce
-- Base: views limpas (entregues, jan/2017 a ago/2018)
-- Receita = soma de price (sem frete)
-- =====================================================


-- PERGUNTA 1: Como a receita evoluiu mês a mês?
WITH mensal AS (
    SELECT
        DATE_TRUNC('month', o.order_purchase_timestamp)::date AS mes,
        COUNT(DISTINCT o.order_id) AS pedidos,
        SUM(i.price) AS receita
    FROM vw_pedidos_entregues o
    JOIN vw_itens_entregues i ON i.order_id = o.order_id
    GROUP BY 1
)
SELECT
    mes,
    pedidos,
    ROUND(receita, 2) AS receita,
    ROUND(receita / pedidos, 2) AS ticket_medio,
    ROUND(100.0 * (receita - LAG(receita) OVER (ORDER BY mes))
          / LAG(receita) OVER (ORDER BY mes), 1) AS var_pct_mes_anterior
FROM mensal
ORDER BY mes;


-- PERGUNTA 2: Quais categorias concentram a receita?
SELECT
    categoria,
    COUNT(DISTINCT order_id) AS pedidos,
    ROUND(SUM(price), 2) AS receita,
    ROUND(100.0 * SUM(price) / SUM(SUM(price)) OVER (), 1) AS pct_receita
FROM vw_itens_entregues
GROUP BY categoria
ORDER BY receita DESC
LIMIT 10;


-- PERGUNTA 3: Quais estados concentram a receita?
WITH por_estado AS (
    SELECT
        c.customer_state AS estado,
        COUNT(DISTINCT o.order_id) AS pedidos,
        ROUND(SUM(i.price), 2) AS receita,
        ROUND(SUM(i.price) / COUNT(DISTINCT o.order_id), 2) AS ticket_medio,
        ROUND(AVG(i.freight_value), 2) AS frete_medio_item,
        ROUND(100.0 * SUM(i.price) / SUM(SUM(i.price)) OVER (), 1) AS pct_receita
    FROM vw_pedidos_entregues o
    JOIN customers c          ON c.customer_id = o.customer_id
    JOIN vw_itens_entregues i ON i.order_id = o.order_id
    GROUP BY c.customer_state
)
SELECT *,
    ROUND(SUM(pct_receita) OVER (ORDER BY receita DESC), 1) AS pct_acumulado
FROM por_estado
ORDER BY receita DESC;


-- PERGUNTA 4: Quais são as 10 cidades que mais vendem?
SELECT
    c.customer_city AS cidade,
    c.customer_state AS estado,
    COUNT(DISTINCT o.order_id) AS pedidos,
    ROUND(SUM(i.price), 2) AS receita
FROM vw_pedidos_entregues o
JOIN customers c          ON c.customer_id = o.customer_id
JOIN vw_itens_entregues i ON i.order_id = o.order_id
GROUP BY c.customer_city, c.customer_state
ORDER BY receita DESC
LIMIT 10;


-- PERGUNTA 5: Prazo real vs prometido e % de atraso por estado
SELECT
    c.customer_state AS estado,
    COUNT(*) AS pedidos,
    ROUND(AVG(o.dias_entrega), 1) AS dias_reais,
    ROUND(AVG(o.order_estimated_delivery_date::date - o.order_purchase_timestamp::date), 1) AS dias_prometidos,
    ROUND(100.0 * AVG(CASE WHEN o.atrasado THEN 1 ELSE 0 END), 1) AS pct_atrasados
FROM vw_pedidos_entregues o
JOIN customers c ON c.customer_id = o.customer_id
GROUP BY c.customer_state
ORDER BY dias_reais DESC;


-- PERGUNTA 6: % de pedidos atrasados por mês
SELECT
    DATE_TRUNC('month', order_purchase_timestamp)::date AS mes,
    COUNT(*) AS pedidos,
    ROUND(AVG(dias_entrega), 1) AS dias_reais,
    ROUND(100.0 * AVG(CASE WHEN atrasado THEN 1 ELSE 0 END), 1) AS pct_atrasados
FROM vw_pedidos_entregues
GROUP BY 1
ORDER BY 1;

-- PERGUNTA 7: Atraso derruba a nota de avaliação?
SELECT
    CASE WHEN o.atrasado THEN 'Atrasado' ELSE 'No prazo' END AS situacao,
    COUNT(*) AS pedidos,
    ROUND(AVG(r.review_score), 2) AS nota_media,
    ROUND(100.0 * AVG(CASE WHEN r.review_score <= 2 THEN 1 ELSE 0 END), 1) AS pct_notas_baixas
FROM vw_pedidos_entregues o
JOIN vw_review_por_pedido r ON r.order_id = o.order_id
GROUP BY o.atrasado
ORDER BY o.atrasado DESC;


-- PERGUNTA 8: Quanto mais dias de atraso, pior a nota?
WITH base AS (
    SELECT
        (o.order_delivered_customer_date::date
         - o.order_estimated_delivery_date::date) AS dias_de_atraso,
        r.review_score
    FROM vw_pedidos_entregues o
    JOIN vw_review_por_pedido r ON r.order_id = o.order_id
)
SELECT
    CASE
        WHEN dias_de_atraso <= 0 THEN '1. No prazo'
        WHEN dias_de_atraso <= 3 THEN '2. 1 a 3 dias de atraso'
        WHEN dias_de_atraso <= 7 THEN '3. 4 a 7 dias de atraso'
        ELSE '4. Mais de 7 dias de atraso'
    END AS faixa,
    COUNT(*) AS pedidos,
    ROUND(AVG(review_score), 2) AS nota_media
FROM base
GROUP BY 1
ORDER BY 1;

-- PERGUNTA 9: Scorecard dos 20 maiores vendedores (mín. 50 pedidos)
WITH pedido_vendedor AS (
    SELECT seller_id, order_id, SUM(price) AS receita
    FROM vw_itens_entregues
    GROUP BY seller_id, order_id
)
SELECT
    pv.seller_id,
    COUNT(*) AS pedidos,
    ROUND(SUM(pv.receita), 2) AS receita,
    ROUND(AVG(r.review_score), 2) AS nota_media,
    ROUND(AVG(o.dias_entrega), 1) AS dias_entrega,
    ROUND(100.0 * AVG(CASE WHEN o.atrasado THEN 1 ELSE 0 END), 1) AS pct_atrasados
FROM pedido_vendedor pv
JOIN vw_pedidos_entregues o ON o.order_id = pv.order_id
LEFT JOIN vw_review_por_pedido r ON r.order_id = pv.order_id
GROUP BY pv.seller_id
HAVING COUNT(*) >= 50
ORDER BY receita DESC
LIMIT 20;

-- PERGUNTA 10: Quem demora pra postar? (tempo do vendedor vs tempo da transportadora)
WITH pedido_vendedor AS (
    SELECT DISTINCT seller_id, order_id
    FROM vw_itens_entregues
)
SELECT
    pv.seller_id,
    COUNT(*) AS pedidos,
    ROUND(AVG(o.order_delivered_carrier_date::date
            - o.order_purchase_timestamp::date), 1) AS dias_ate_postagem,
    ROUND(AVG(o.order_delivered_customer_date::date
            - o.order_delivered_carrier_date::date), 1) AS dias_transporte
FROM pedido_vendedor pv
JOIN orders o ON o.order_id = pv.order_id
WHERE o.order_delivered_carrier_date IS NOT NULL
GROUP BY pv.seller_id
HAVING COUNT(*) >= 200
ORDER BY dias_ate_postagem DESC
LIMIT 10;