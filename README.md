# Análise de E-commerce com SQL: receita, entrega e avaliação dos clientes (Olist)

Projeto de portfólio em **PostgreSQL** sobre a base pública da Olist (marketplace brasileiro, ~100 mil pedidos entre 2016 e 2018). A partir de 8 tabelas, respondi 10 perguntas de negócio sobre **receita, geografia, prazo de entrega, satisfação dos clientes e desempenho de vendedores**.

> **Resumo em 3 linhas:** o crescimento de 2017 veio de volume e travou em 2018; a receita é muito concentrada em SP, RJ e MG; e o atraso na entrega derruba a nota do cliente de 4,3 para 2,3, já no primeiro dia de atraso.

![Dashboard do projeto](imagens/00_dashboard.png)
---

## Perguntas respondidas

| # | Pergunta de negócio |
|---|---|
| 1 | Como a receita evoluiu mês a mês? |
| 2 | Quais categorias concentram a receita? |
| 3 | Quais estados concentram a receita? |
| 4 | Quais cidades mais vendem? |
| 5 | Qual o prazo real vs. prometido e o % de atraso por estado? |
| 6 | Em quais meses o atraso foi pior? |
| 7 | O atraso derruba a nota de avaliação? |
| 8 | Quanto mais dias de atraso, pior a nota? |
| 9 | Como estão os maiores vendedores (scorecard)? |
| 10 | Quem demora para postar: o vendedor ou a transportadora? |

## Base de dados

- **Fonte:** [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce) (Kaggle).
- **Tabelas usadas (8):** `customers`, `sellers`, `products`, `product_category_translation`, `orders`, `order_items`, `order_payments`, `order_reviews`.
- **Não usada:** tabela de geolocalização (~1 milhão de linhas, sem necessidade de utilização para este projeto).
- **Observação:** a tabela de pagamentos foi carregada, mas não entrou nas análises.

## Ferramentas e técnicas

- **PostgreSQL** + pgAdmin
- `JOIN` (inclusive `LEFT JOIN`), `GROUP BY`, `HAVING`, `CASE WHEN`
- **CTEs** (`WITH`) para organizar consultas em etapas
- **Funções de janela:** `ROW_NUMBER()` (uma review por pedido), `LAG()` (variação mês a mês) e `SUM() OVER` (participação no total e percentual acumulado)
- **Views** para centralizar as regras de limpeza e não repetir filtros

## Estrutura do repositório

```
├── 01_criacao_das_tabelas.sql     # criação das tabelas (CREATE TABLE)
├── 02_views_limpas.sql            # views com as regras de limpeza
├── 03_analises.sql                # as 10 perguntas de negócio, comentadas
├── imagens/                       # gráficos e prints dos resultados
├── dashboard_olist.pbix           # dashboard no Power BI
├── .gitattributes                 # configuração para o GitHub reconhecer o SQL
└── README.md
```

## Metodologia: decisões de limpeza

Antes de analisar, validei a base e tomei as decisões abaixo. Todas estão implementadas em `02_views_limpas.sql`.

| Decisão | Motivo |
|---|---|
| **Janela de análise: jan/2017 a ago/2018** | Set/out/dez de 2016 e set/out de 2018 têm entre 1 e 324 pedidos, contra mais de 6 mil nos meses cheios. Incluí-los criaria uma queda falsa nos gráficos. |
| **Apenas pedidos entregues** (`delivered`, 97% da base) | Receita e prazo só fazem sentido para pedidos concluídos. |
| **Receita = soma de `price` (sem frete)** | O frete é analisado separadamente. |
| **Uma review por pedido (a mais recente)** | 543 pedidos têm 2 reviews e 4 têm 3. Sem esse tratamento, o `JOIN` infla a contagem de pedidos. Usei `ROW_NUMBER()`. |
| **8 pedidos "entregues" sem data de entrega** | Excluídos dos cálculos de prazo. |
| **775 pedidos sem nenhum item** | Verifiquei: são `unavailable`, `canceled` e outros status, nenhum entregue. Já ficam fora pelo filtro. |
| **Atraso = data de entrega depois da data prometida** | Comparação feita em dias (sem horário), para não marcar como atraso quem recebeu no próprio dia prometido. |

**Resultado das views:** 96.203 pedidos entregues, 98.673 reviews (uma por pedido) e 109.872 itens.

## Principais achados

### 1. O crescimento de 2017 foi de volume e travou em 2018
- A receita mensal saiu de ~R$ 112 mil (jan/2017) para ~R$ 988 mil em **nov/2017**, pico de toda a série (+52% sobre outubro, efeito da Black Friday). Dezembro caiu 26,5%.
- De jan a ago/2018 a receita ficou numa faixa de R$ 830 mil a R$ 980 mil, **sem tendência de alta**.
- O ticket médio ficou estável (R$ 125 a R$ 149): o crescimento veio de **mais pedidos**, e não de pedidos maiores.
- Receita total na janela analisada: cerca de **R$ 13,2 milhões**.

![Receita mensal](imagens/01_receita_mensal.png)

### 2. Categorias pulverizadas, mas com perfis diferentes
- Nenhuma categoria domina: a líder (`health_beauty`) tem 9,3% e as 10 maiores somam cerca de 62%.
- `bed_bath_table` tem **mais pedidos** (9.267), mas só a 3ª receita; `watches_gifts` tem menos pedidos (5.489) e a 2ª receita. A receita por pedido é de ~R$ 212 contra ~R$ 110: volume e valor contam histórias diferentes.

### 3. Receita muito concentrada geograficamente
- **SP = 38,4%** da receita; SP + RJ + MG = **63,4%**; 7 estados passam de **81%**.
- A cidade de São Paulo sozinha responde por ~14% da receita, e as 10 maiores cidades por cerca de um terço.
- O frete médio por item vai de R$ 15 (SP) a R$ 43 (RR), quase 3 vezes mais.

![Receita por estado](imagens/04_receita_por_estado.png)

### 4. Entrega: lenta no Norte/Nordeste, e o RJ é o ponto de atenção
- SP entrega em **8,7 dias**; RR em **29,9 dias**. Os estados mais lentos são também os de frete mais alto (correlação, não prova de causa).
- O prazo prometido é bem folgado: SP promete 19,7 dias e entrega em 8,7. Por isso estados como AM, AP e RO têm só ~3% de atraso mesmo entregando em 20+ dias. **Um % de atraso baixo pode refletir promessa generosa, e não serviço bom.**
- O **RJ**, 2º maior mercado (12.310 pedidos), tem **12,1% de atraso**, quase o triplo de SP (4,5%) e MG (4,6%). Em números absolutos são ~1.500 pedidos atrasados no RJ contra ~1.800 em SP, com um terço do volume.
- Nordeste com os maiores percentuais: AL (21,5%), MA (17,5%) e SE (15,4%).
- Dois picos de atraso: **nov/2017 (12,4%)**, na Black Friday, e **mar/2018 (19,0%)**, o pior mês da série (fev/2018: 14,1%). Depois a operação melhorou: o prazo médio caiu de 16,2 dias (mar/2018) para 7,7 dias (ago/2018).
- Mesmo com a entrega melhorando em jun/ago de 2018, a receita não cresceu, então o atraso, sozinho, não explica o platô de 2018.

![Atraso por mês](imagens/02_atraso_por_mes.png)

### 5. O atraso destrói a avaliação, e a queda começa no primeiro dia

| Situação | Pedidos | Nota média |
|---|---|---|
| No prazo | 89.182 | **4,29** |
| 1 a 3 dias de atraso | 1.851 | 3,29 |
| 4 a 7 dias de atraso | 1.748 | 2,10 |
| Mais de 7 dias de atraso | 2.779 | **1,70** |

- Pedidos atrasados: nota média **2,27** e **62,4%** de notas baixas (1 ou 2), contra 9,2% nos pedidos no prazo.
- Só ~6,7% dos pedidos atrasam, mas eles respondem por **cerca de um terço de todas as notas baixas**.
- **Atenção:** os outros dois terços das notas baixas vêm de pedidos entregues no prazo. O atraso é o maior fator isolado, mas não o único.
- 44% dos pedidos atrasados passam de 7 dias, a faixa em que a nota praticamente chega ao fundo.

![Nota por faixa de atraso](imagens/03_nota_por_atraso.png)

### 6. Vendedores: um grande com desempenho ruim e um padrão a seguir
Os 20 maiores vendedores (mínimo de 50 pedidos) somam ~R$ 2,8 milhões, cerca de **21% da receita**, e são menos de 1% dos 3.095 vendedores da base.

| Vendedor | Pedidos | Receita | Nota | Dias de entrega | % atraso |
|---|---|---|---|---|---|
| `7c67e144…` | 973 | R$ 187 mil | **3,50** | **22,3** | 9,1% |
| `4a3ca931…` | 1.772 | R$ 197 mil | 3,85 | 14,4 | 9,7% |
| `7d13fca1…` | 558 | R$ 112 mil | 4,04 | 15,7 | **11,5%** |
| `53243585…` | 348 | R$ 218 mil | 4,19 | 13,3 | **3,4%** |

- O `7c67e144` é o 5º em receita, mas tem a **pior nota** e a **entrega mais lenta** do grupo, quase o dobro dos demais.
- Separando o prazo em duas etapas, o problema aparece na origem: ele leva **11,9 dias para postar** o pedido (a maioria dos vendedores grandes leva de 5 a 8), enquanto o transporte dele (10,4 dias) está na média. **O gargalo é o processamento do vendedor, não a logística.** Com a postagem na média, a entrega cairia de 22 para ~16 a 17 dias.

## Recomendações (olhar de quem vem da área de Compras)

1. **Atacar a cauda longa de atrasos** (mais de 7 dias), priorizando RJ e Nordeste: é onde a nota mais despenca.
2. **Gerir vendedores como fornecedores:** scorecard com nota, prazo e atraso. Para o vendedor com postagem lenta, reunião com plano de ação e, se não houver melhora, avaliar a troca.
3. **Rever a política de prazo prometido**, já que o prazo informado é folgado e esconde diferenças reais de desempenho entre regiões.
4. **Planejar capacidade para picos** (Black Friday e fev/mar), onde a operação sofreu.
5. **Reduzir a dependência geográfica** de SP, RJ e MG.

## Limitações

- Os dados mostram **associação, não causa**: o atraso está fortemente ligado à nota baixa, mas a base não isola outros fatores (qualidade do produto, divergência com o anúncio etc.).
- Mostro **onde** o vendedor demora, mas não **por quê** (estoque, equipe, processo).
- O prazo de entrega depende também do destino, então comparar vendedores sem considerar a região tem limite.
- Estados pequenos têm poucos pedidos (ex.: RR com 40), então percentuais ali oscilam muito.
- Nos últimos meses, pedidos muito lentos podem ter ficado de fora por a base terminar em out/2018, o que pode melhorar um pouco a aparência do prazo recente.
- Pedidos com itens de vendedores diferentes podem ter o atraso causado por apenas um deles.
- Os dados são de 2016 a 2018 e anonimizados: não representam a operação atual.

## Glossário

| Termo | Significado neste projeto |
|---|---|
| **Receita** | Soma do preço dos itens (`price`), sem frete, de pedidos entregues |
| **Ticket médio** | Receita dividida pelo número de pedidos |
| **Dias de entrega** | Dias entre a compra e a entrega ao cliente |
| **Atraso** | Entrega depois da data prometida ao cliente |
| **Nota baixa** | Avaliação 1 ou 2 (de 1 a 5) |
| **Scorecard** | Tabela que resume o desempenho de cada vendedor (nota, prazo, atraso) |
| **View** | Consulta salva com nome, usada como se fosse uma tabela |
| **Função de janela** | Cálculo feito sobre um grupo de linhas sem juntá-las em uma só |

## Como reproduzir

1. Baixe a base no [Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce).
2. Crie um banco chamado `olist` no PostgreSQL.
3. Execute `01_criacao_das_tabelas.sql` e importe cada CSV na tabela correspondente (pgAdmin: *Import/Export Data*, formato CSV, cabeçalho ligado, UTF-8).
4. Execute `02_views_limpas.sql`.
5. Execute as consultas de `03_analises.sql`.

## Sobre mim

Sou graduado em Administração, com mais de 7 anos de experiência em Compras (negociação, homologação de fornecedores e contratos), e estou fazendo a transição para Análise de Dados. Este é meu segundo projeto de portfólio; o primeiro foi uma análise de gastos de compras com Python e Power BI: [analise-spend-fornecedores](https://github.com/GabrieLima18/analise-spend-fornecedores).

[LinkedIn](https://www.linkedin.com/in/gabriel-correia-656a74180) · [E-mail](mailto:gabrielcorreia1806@gmail.com)
