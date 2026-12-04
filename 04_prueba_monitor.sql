-- Ejecutar exclusivamente como ECO_MONITOR (F5). No deja datos de prueba.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SELECT USER AS usuario FROM dual;
SELECT id_material,nombre,puntos_kg FROM ecobarrio.material;
SELECT * FROM ecobarrio.v_socios_monitor;
SAVEPOINT prueba_monitor;
INSERT INTO ecobarrio.entrega(id_entrega,id_socio,id_punto) VALUES(98,3,4);
INSERT INTO ecobarrio.detalle_entrega(id_entrega,id_material,kg) VALUES(98,1,2);
DECLARE dummy NUMBER;
BEGIN
 BEGIN
  EXECUTE IMMEDIATE 'UPDATE ecobarrio.socio SET saldo_puntos=999 WHERE id_socio=3';
  RAISE_APPLICATION_ERROR(-20991,'Permiso indebido de actualizacion');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE NOT IN (-1031,-942) THEN RAISE; END IF; DBMS_OUTPUT.PUT_LINE('OK: modificacion de saldo denegada'); END;
 BEGIN
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ecobarrio.socio' INTO dummy;
  RAISE_APPLICATION_ERROR(-20991,'Permiso indebido de lectura');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE NOT IN (-1031,-942) THEN RAISE; END IF; DBMS_OUTPUT.PUT_LINE('OK: lectura directa de socios denegada'); END;
 BEGIN
  EXECUTE IMMEDIATE 'INSERT INTO ecobarrio.movimiento_puntos(id_socio,tipo_movimiento,cantidad_puntos,descripcion) VALUES(3,''AJUSTE'',100,''Prueba'')';
  RAISE_APPLICATION_ERROR(-20991,'Permiso indebido de movimiento');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE NOT IN (-1031,-942) THEN RAISE; END IF; DBMS_OUTPUT.PUT_LINE('OK: movimiento directo denegado'); END;
END;
/
ROLLBACK TO prueba_monitor;
PROMPT Insercion autorizada; cambios revertidos.
