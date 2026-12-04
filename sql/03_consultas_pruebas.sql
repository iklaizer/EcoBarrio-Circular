-- Ejecutar como ECOBARRIO en XEPDB1. F5 para todo; Ctrl+Enter por consulta.
SET SERVEROUTPUT ON
SET DEFINE OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
PROMPT Q1 - CTE recursiva: red completa de acopio (7 filas)
WITH red (id_punto,nombre,nivel,id_padre,ruta) AS (
 SELECT id_punto,nombre,nivel,id_padre,CAST(nombre AS VARCHAR2(4000)) FROM punto_acopio WHERE id_padre IS NULL
 UNION ALL
 SELECT p.id_punto,p.nombre,p.nivel,p.id_padre,CAST(r.ruta||' / '||p.nombre AS VARCHAR2(4000))
 FROM punto_acopio p JOIN red r ON p.id_padre=r.id_punto
)
SEARCH DEPTH FIRST BY id_punto SET orden
CYCLE id_punto SET ciclo TO 'S' DEFAULT 'N'
SELECT id_punto,nivel,nombre,ruta,ciclo FROM red ORDER BY orden;
PROMPT Q2 - JSON: fichas y propiedades especificas
SELECT nombre,JSON_VALUE(ficha_tecnica,'$.polimero') AS polimero,
 JSON_VALUE(ficha_tecnica,'$.limpieza') AS limpieza,
 JSON_VALUE(ficha_tecnica,'$.voltaje' RETURNING NUMBER) AS voltaje
FROM material ORDER BY id_material;
PROMPT Q3 - JOIN: trazabilidad por entrega y material (6 filas)
SELECT e.id_entrega,TO_CHAR(e.fecha,'YYYY-MM-DD') AS fecha,s.nombre AS socio,p.nombre AS punto, mo.nombre AS monitor,
 m.nombre AS material,de.kg,de.puntos_kg_aplicados,de.kg*de.puntos_kg_aplicados AS puntos
FROM entrega e JOIN socio s ON s.id_socio=e.id_socio
JOIN punto_acopio p ON p.id_punto=e.id_punto
JOIN monitor mo ON mo.id_monitor=e.id_monitor
JOIN detalle_entrega de ON de.id_entrega=e.id_entrega JOIN material m ON m.id_material=de.id_material
ORDER BY e.id_entrega,m.id_material;
PROMPT Q4 - LEFT JOIN y agregacion: socios con o sin aportes
SELECT s.id_socio,s.nombre,COUNT(DISTINCT e.id_entrega) AS entregas,
 NVL(SUM(de.kg),0) AS kilos,NVL(SUM(de.kg*de.puntos_kg_aplicados),0) AS puntos_calculados,s.saldo_puntos
FROM socio s LEFT JOIN entrega e ON s.id_socio=e.id_socio
LEFT JOIN detalle_entrega de ON de.id_entrega=e.id_entrega
GROUP BY s.id_socio,s.nombre,s.saldo_puntos ORDER BY s.id_socio;
PROMPT Q5 - GROUP BY HAVING: materiales con al menos 10 kg
SELECT m.nombre,SUM(de.kg) AS kilos,ROUND(AVG(de.kg),3) AS promedio_linea
FROM detalle_entrega de JOIN material m ON m.id_material=de.id_material
GROUP BY m.nombre HAVING SUM(de.kg)>=10 ORDER BY kilos DESC;
PROMPT Q6 - Auditoria: entrega 2, 55 kg
SELECT a.id_entrega,s.nombre,a.kg_detectados,e.kg_total,a.estado
FROM alerta_entrega a JOIN entrega e ON a.id_entrega=e.id_entrega JOIN socio s ON s.id_socio=e.id_socio ORDER BY a.id_entrega;
PROMPT Q7 - Ventas: 45 kg y 16250 CLP
SELECT v.id_despacho,p.nombre,v.kg_total,v.monto_total,TO_CHAR(v.fecha_retiro,'YYYY-MM-DD') AS retiro
FROM v_despacho_total v JOIN planta_recicladora p ON p.id_planta=v.id_planta ORDER BY v.id_despacho;
PROMPT Q8 - VCM: campanas y kilos recibidos
SELECT c.nombre,COUNT(DISTINCT e.id_entrega) AS entregas,NVL(SUM(de.kg),0) AS kilos
FROM campana c LEFT JOIN entrega e ON c.id_campana=e.id_campana LEFT JOIN detalle_entrega de ON de.id_entrega=e.id_entrega
GROUP BY c.id_campana,c.nombre;
PROMPT Q9 - Conciliacion y objetos invalidos (ambas deben devolver cero filas)
SELECT * FROM v_inconsistencias;
SELECT object_name,object_type,status FROM user_objects WHERE status='INVALID';
PROMPT Q10 - Inventario teorico global, sin mermas ni transferencias (solo indicador)
WITH recibidos AS (SELECT id_material,SUM(kg) kg FROM detalle_entrega GROUP BY id_material),
 vendidos AS (SELECT dd.id_material,SUM(dd.kg) kg FROM detalle_despacho dd JOIN despacho d ON d.id_despacho=dd.id_despacho WHERE d.fecha_retiro IS NOT NULL GROUP BY dd.id_material)
SELECT m.nombre,NVL(r.kg,0) AS recibido,NVL(v.kg,0) AS retirado,NVL(r.kg,0)-NVL(v.kg,0) AS diferencia
FROM material m LEFT JOIN recibidos r ON r.id_material=m.id_material LEFT JOIN vendidos v ON v.id_material=m.id_material ORDER BY m.id_material;
PROMPT Q11 - Historial de puntos y saldo progresivo
SELECT mp.id_movimiento,s.nombre,mp.tipo_movimiento,mp.id_entrega,mp.id_material,mp.cantidad_puntos,
 SUM(mp.cantidad_puntos) OVER(PARTITION BY mp.id_socio ORDER BY mp.id_movimiento ROWS UNBOUNDED PRECEDING) saldo_progresivo
FROM movimiento_puntos mp JOIN socio s ON s.id_socio=mp.id_socio ORDER BY mp.id_socio,mp.id_movimiento;
PROMPT Pruebas automatizadas sobre datos iniciales (sin cambios persistentes)
DECLARE
 v NUMBER; v2 NUMBER;
 PROCEDURE exigir(p_ok BOOLEAN,p_msg VARCHAR2) IS
 BEGIN IF p_ok IS NULL OR NOT p_ok THEN RAISE_APPLICATION_ERROR(-20990,p_msg); END IF; DBMS_OUTPUT.PUT_LINE('OK: '||p_msg); END;
BEGIN
 SELECT saldo_puntos INTO v FROM socio WHERE id_socio=1; exigir(v=282,'Socio 1: 282 puntos');
 SELECT saldo_puntos INTO v FROM socio WHERE id_socio=2; exigir(v=575,'Socio 2: 575 puntos');
 SELECT COUNT(*) INTO v FROM alerta_entrega WHERE id_entrega=2 AND kg_detectados=55; exigir(v=1,'Alerta inicial 55 kg');
 SELECT monto_total INTO v FROM v_despacho_total WHERE id_despacho=1; exigir(v=16250,'Venta inicial 16250 CLP');
 SELECT COUNT(*) INTO v FROM v_inconsistencias; exigir(v=0,'Conciliacion inicial');
 SELECT COUNT(*) INTO v FROM movimiento_puntos; exigir(v=6,'Seis movimientos iniciales');
 SELECT COUNT(*) INTO v FROM user_tables; exigir(v=15,'Quince tablas del esquema nuevo');
 SAVEPOINT pruebas;
 INSERT INTO entrega(id_entrega,id_socio,id_punto) VALUES(99,3,4);
 INSERT INTO detalle_entrega(id_entrega,id_material,kg) VALUES(99,1,50);
 SELECT COUNT(*) INTO v FROM alerta_entrega WHERE id_entrega=99; exigir(v=0,'Exactamente 50 kg sin alerta');
 INSERT INTO detalle_entrega(id_entrega,id_material,kg) VALUES(99,2,1);
 INSERT INTO detalle_entrega(id_entrega,id_material,kg) VALUES(99,3,1);
 SELECT COUNT(*),MAX(kg_detectados) INTO v,v2 FROM alerta_entrega WHERE id_entrega=99;
 exigir(v=1 AND v2=51,'Cruce del umbral: una sola alerta a 51 kg');
 SELECT saldo_puntos INTO v FROM socio WHERE id_socio=3; exigir(v=524,'Puntos automaticos 524');
 INSERT INTO movimiento_puntos(id_socio,tipo_movimiento,cantidad_puntos,descripcion) VALUES(3,'CANJE',-100,'Debito de prueba sin catalogo');
 SELECT saldo_puntos INTO v FROM socio WHERE id_socio=3; exigir(v=424,'Debito registrado');
 INSERT INTO movimiento_puntos(id_socio,tipo_movimiento,cantidad_puntos,descripcion) VALUES(3,'AJUSTE',10,'Ajuste de prueba');
 SELECT saldo_puntos INTO v FROM socio WHERE id_socio=3; exigir(v=434,'Ajuste registrado');
 BEGIN
  INSERT INTO movimiento_puntos(id_socio,tipo_movimiento,cantidad_puntos,descripcion) VALUES(3,'CANJE',-500,'Prueba saldo insuficiente');
  RAISE_APPLICATION_ERROR(-20991,'Debito indebido');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE<>-20008 THEN RAISE; END IF; DBMS_OUTPUT.PUT_LINE('OK: saldo insuficiente rechazado'); END;
 SELECT COUNT(*) INTO v FROM v_inconsistencias; exigir(v=0,'Conciliacion con debitos y ajustes');
 UPDATE material SET puntos_kg=99 WHERE id_material=1;
 SELECT puntos_kg_aplicados INTO v FROM detalle_entrega WHERE id_entrega=99 AND id_material=1; exigir(v=10,'Tarifa historica preservada');
 BEGIN
  INSERT INTO detalle_entrega(id_entrega,id_material,kg) VALUES(99,4,-2);
  RAISE_APPLICATION_ERROR(-20991,'Peso invalido aceptado');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE<>-20003 THEN RAISE; END IF; DBMS_OUTPUT.PUT_LINE('OK: peso negativo rechazado'); END;
 BEGIN
  INSERT INTO punto_acopio(id_punto,id_comuna,nombre,direccion,nivel,id_padre,nivel_padre) VALUES(99,1,'Invalido','Demo',3,1,2);
  RAISE_APPLICATION_ERROR(-20991,'Jerarquia invalida aceptada');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE<>-2291 THEN RAISE; END IF; DBMS_OUTPUT.PUT_LINE('OK: padre incorrecto rechazado'); END;
 BEGIN
  UPDATE material SET ficha_tecnica='no es JSON' WHERE id_material=1;
  RAISE_APPLICATION_ERROR(-20991,'JSON invalido aceptado');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE<>-2290 THEN RAISE; END IF; DBMS_OUTPUT.PUT_LINE('OK: JSON invalido rechazado'); END;
 BEGIN
  UPDATE detalle_entrega SET kg=2 WHERE id_entrega=99 AND id_material=1;
  RAISE_APPLICATION_ERROR(-20991,'Cambio historico aceptado');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE<>-20005 THEN RAISE; END IF; DBMS_OUTPUT.PUT_LINE('OK: historial protegido'); END;
 ROLLBACK TO pruebas;
 SELECT COUNT(*) INTO v FROM entrega WHERE id_entrega=99; exigir(v=0,'Rollback elimina datos de prueba');
 SELECT saldo_puntos INTO v FROM socio WHERE id_socio=3; exigir(v=0,'Rollback revierte puntos');
 SELECT COUNT(*) INTO v FROM movimiento_puntos; exigir(v=6,'Rollback revierte movimientos');
END;
/
