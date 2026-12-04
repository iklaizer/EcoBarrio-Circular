-- Ejecutar una sola vez como SYSTEM conectado al servicio XEPDB1 (F5).
-- Sustituir ambas contrasenas de ejemplo antes de ejecutar. No publicar credenciales reales.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
SELECT SYS_CONTEXT('USERENV','CON_NAME') AS contenedor FROM dual;
BEGIN
 IF SYS_CONTEXT('USERENV','CON_NAME') <> 'XEPDB1' THEN
  RAISE_APPLICATION_ERROR(-20000,'Conectar a XEPDB1, no al contenedor raiz');
 END IF;
END;
/
CREATE ROLE administrador_cooperativa;
CREATE ROLE monitor_terreno;
CREATE USER ecobarrio IDENTIFIED BY "EcoAdmin_2026_Cambiar" DEFAULT TABLESPACE users QUOTA 100M ON users;
CREATE USER eco_monitor IDENTIFIED BY "EcoMonitor_2026_Cambiar" DEFAULT TABLESPACE users;
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE TRIGGER, CREATE SEQUENCE TO administrador_cooperativa;
GRANT CREATE SESSION TO monitor_terreno;
GRANT administrador_cooperativa TO ecobarrio;
GRANT monitor_terreno TO eco_monitor;
