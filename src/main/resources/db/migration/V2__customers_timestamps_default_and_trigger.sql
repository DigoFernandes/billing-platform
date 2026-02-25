-- Defaults para insert
ALTER TABLE customers
    ALTER COLUMN created_at SET DEFAULT now(),
    ALTER COLUMN updated_at SET DEFAULT now();
--garante atualização caso já tenha dados sem os timestamps
UPDATE customers
SET created_at = COALESCE(created_at, now()),
    updated_at = COALESCE(updated_at, now());
WHERE created_at IS NULL OR updated_at IS NULL;
-- função para atualizar updated_at
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = now();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

--Trigger (remove se já existir para evitar erros)
DROP TRIGGER IF EXISTS tr_customers_updated_at ON customers;

CREATE TRIGGER tr_customers_updated_at
BEFORE UPDATE ON customers
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();


