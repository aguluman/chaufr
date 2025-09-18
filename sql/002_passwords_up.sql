-- Passwords table
DROP TABLE IF EXISTS passwords CASCADE;
CREATE TABLE passwords (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id uuid NOT NULL,
    owner_type varchar(10) NOT NULL CHECK (owner_type IN ('user', 'driver')),
    password_hash text NOT NULL,
    salt text,
    last_used timestamptz,
    created_at timestamptz DEFAULT now(),
    updated_at timestamptz DEFAULT now(),
    deleted_at timestamptz
);

CREATE TRIGGER passwords_set_updated_at
BEFORE UPDATE ON passwords
FOR EACH ROW
EXECUTE FUNCTION set_updated_at();
