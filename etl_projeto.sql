WITH tb_transacoes AS (
    SELECT IdTransacao,
            idCliente,
            datetime(substr(DtCriacao, 1, 19)) AS DtCriacao,
            QtdePontos,
            julianday('{date}') - julianday(substr(DtCriacao, 1, 10))  AS DtDiff,
            CAST(strftime('%H', substr(DtCriacao, 1, 19)) AS INTEGER) AS Dthora
    FROM transacoes
    WHERE DtCriacao < '{date}'
),

tb_cliente AS (

    SELECT idCliente,
            datetime(substr(DtCriacao, 1, 19)) AS DtCriacao,
            julianday('{date}') - julianday(substr(DtCriacao, 1, 10)) AS IdadeBase
    FROM clientes
),

tb_sumario_transacoes AS (

    SELECT  
        DISTINCT(idCliente),
        
        COUNT(IdTransacao) AS qtdeTransacoesVida,
        COUNT(CASE WHEN DtDiff <= 56 THEN IdTransacao END) AS QtdeTransacoesD56,
        COUNT(CASE WHEN DtDiff <= 28 THEN IdTransacao END) AS QtdeTransacoesD28,
        COUNT(CASE WHEN DtDiff <= 14 THEN IdTransacao END) AS QtdeTransacoesD14,
        COUNT(CASE WHEN DtDiff <= 7 THEN IdTransacao END) AS QtdeTransacoesD7,

        SUM(qtdePontos) AS SaldoPontos,

        MIN(DtDiff) AS DiasUltimaInteracao,

        SUM(CASE WHEN QtdePontos > 0 THEN QtdePontos ELSE 0 END) AS qtdePontosPositivoVida,
        SUM(CASE WHEN QtdePontos > 0 AND DtDiff <= 56 THEN qtdePontos ELSE 0 END) AS QtdePontosPositivo56,
        SUM(CASE WHEN QtdePontos > 0 AND DtDiff <= 28 THEN qtdePontos ELSE 0 END) AS QtdePontosPositivo28,
        SUM(CASE WHEN QtdePontos > 0 AND DtDiff <= 14 THEN qtdePontos ELSE 0 END) AS QtdePontosPositivo14,
        SUM(CASE WHEN QtdePontos > 0 AND DtDiff <=  7 THEN qtdePontos ELSE 0 END) AS QtdePontosPositivo7,

        SUM(CASE WHEN QtdePontos < 0 THEN QtdePontos ELSE 0 END) AS qtdePontoNegativoVida,
        SUM(CASE WHEN QtdePontos < 0 AND DtDiff <= 56 THEN qtdePontos ELSE 0 END) AS QtdePontoNegativo56,
        SUM(CASE WHEN QtdePontos < 0 AND DtDiff <= 28 THEN qtdePontos ELSE 0 END) AS QtdePontoNegativo28,
        SUM(CASE WHEN QtdePontos < 0 AND DtDiff <= 14 THEN qtdePontos ELSE 0 END) AS QtdePontoNegativo14,
        SUM(CASE WHEN QtdePontos < 0 AND DtDiff <=  7 THEN qtdePontos ELSE 0 END) AS QtdePontoNegativo7      
    FROM tb_transacoes
    GROUP BY idCliente
),

tb_transacao_produto AS (

    SELECT t1.*,
            t2.IdProduto,
            t3.DescNomeProduto,
            t3.DescCategoriaProduto

    FROM tb_transacoes AS t1
    LEFT JOIN transacao_produto AS t2
    ON t1.IdTransacao = t2.IdTransacao

    LEFT JOIN produtos AS t3
    ON t2.IdProduto = t3.IdProduto

),

tb_cliente_produto AS (

    SELECT  idCliente,
            DescNomeProduto,
            COUNT(*) AS qtdeVida,
            COUNT(CASE WHEN DtDiff <= 56 THEN IdTransacao END) AS Qtde56,
            COUNT(CASE WHEN DtDiff <= 28 THEN IdTransacao END) AS Qtde28,
            COUNT(CASE WHEN DtDiff <= 14 THEN IdTransacao END) AS Qtde14,
            COUNT(CASE WHEN DtDiff <= 7 THEN IdTransacao END) AS Qtde7

    FROM tb_transacao_produto
    GROUP BY idCliente,
            DescNomeProduto

),

tb_cliente_produto_rn AS (

    SELECT *,
            row_number() OVER (PARTITION BY IdCliente ORDER BY qtdeVida DESC) AS rnVida,
            row_number() OVER (PARTITION BY IdCliente ORDER BY Qtde56 DESC) AS rnVida56,
            row_number() OVER (PARTITION BY IdCliente ORDER BY Qtde28 DESC) AS rnVida28,
            row_number() OVER (PARTITION BY IdCliente ORDER BY Qtde14 DESC) AS rnVida14,
            row_number() OVER (PARTITION BY IdCliente ORDER BY Qtde7 DESC) AS rnVida7
    FROM tb_cliente_produto

),
tb_cliente_dia AS (

    SELECT IdCliente,
            strftime('%w', DtCriacao) AS DtDia,
            COUNT(*) AS QtdeTransacao
    FROM tb_transacoes
    WHERE dtDiff <= 28
    GROUP BY IdCliente,
        DtDia
),

tb_cliente_dia_rn AS (

    SELECT *,
        row_number() OVER (PARTITION BY IdCliente ORDER BY QtdeTransacao DESC) AS rnDia
    FROM tb_cliente_dia

),

tb_cliente_periodo AS (


    SELECT
            idCliente,
            CASE 
            WHEN Dthora BETWEEN 7 AND 12 THEN 'Manhã'
            WHEN Dthora BETWEEN 13 AND 18 THEN 'Tarde'
            WHEN Dthora BETWEEN 19 AND 23 THEN 'Noite'
            ELSE 'Madrugada' 
            END AS periodo,
            COUNT(IdTransacao) AS qtdeTransacoes
    FROM tb_transacoes
    WHERE DtDiff <= 28 
    GROUP BY 1,2
    ORDER BY qtdeTransacoes DESC
),

tb_cliente_periodo_rn AS (


SELECT *,
        ROW_NUMBER() OVER (PARTITION BY idCliente ORDER BY qtdeTransacoes DESC) AS rnPeriodo
FROM tb_cliente_periodo

),

tb_join AS (
    SELECT t1.*,
            t2.IdadeBase,
            t3.DescNomeProduto AS produtoVida,
            t4.DescNomeProduto AS produtoVida56,
            t5.DescNomeProduto AS produtoVida28,
            t6.DescNomeProduto AS produtoVida14,
            t7.DescNomeProduto AS produtoVida7,
            COALESCE(t8.DtDia, -1) AS dtDia,
            COALESCE(t9.periodo, 'Sem info') AS PeriodoMaisTransacaoD28



    FROM tb_sumario_transacoes AS t1
    LEFT JOIN tb_cliente AS t2
    ON t1.idCliente = t2.idCliente

    LEFT JOIN tb_cliente_produto_rn AS t3
    ON t1.idCliente = t3.idCliente
    AND t3.rnVida = 1

    LEFT JOIN tb_cliente_produto_rn AS t4
    ON t1.idCliente = t4.idCliente
    AND t4.rnVida56 = 1

    LEFT JOIN tb_cliente_produto_rn AS t5
    ON t1.idCliente = t5.idCliente
    AND t5.rnVida28 = 1

    LEFT JOIN tb_cliente_produto_rn AS t6
    ON t1.idCliente = t6.idCliente
    AND t6.rnVida14 = 1

    LEFT JOIN tb_cliente_produto_rn AS t7
    ON t1.idCliente = t7.idCliente
    AND t7.rnVida7 = 1

    LEFT JOIN tb_cliente_dia_rn AS t8
    ON t1.IdCliente = t8.IdCliente
    AND t8.rnDia = 1

    LEFT JOIN tb_cliente_periodo_rn AS t9
    ON t1.IdCliente = t9.IdCliente
    AND t9.rnPeriodo = 1
)


SELECT *
FROM feature_store_cliente

