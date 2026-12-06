import type { MigrationInterface, QueryRunner } from 'typeorm';

export class Ticketing1765036800000 implements MigrationInterface {
  name = 'Ticketing1765036800000';

  async up(q: QueryRunner): Promise<void> {
    // Stripe Connect account that receives a venue's ticket revenue.
    await q.query(`ALTER TABLE venues
      ADD COLUMN stripe_account_id varchar(64),
      ADD COLUMN charges_enabled boolean NOT NULL DEFAULT false`);

    await q.query(`
      CREATE TABLE ticket_tiers (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        event_id uuid NOT NULL REFERENCES events(id) ON DELETE CASCADE,
        name varchar(80) NOT NULL,
        description varchar(500) NOT NULL DEFAULT '',
        price numeric(12, 2) NOT NULL CHECK (price >= 0),
        currency char(3) NOT NULL,
        capacity integer NOT NULL CHECK (capacity >= 0),
        sold integer NOT NULL DEFAULT 0,
        max_per_order smallint NOT NULL DEFAULT 10,
        sales_start timestamptz,
        sales_end timestamptz,
        sort_order smallint NOT NULL DEFAULT 0,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now(),
        CHECK (sold >= 0 AND sold <= capacity)
      )`);
    await q.query(
      `CREATE INDEX ticket_tiers_event_idx ON ticket_tiers (event_id, sort_order)`,
    );

    await q.query(
      `CREATE TYPE order_status AS ENUM ('pending', 'paid', 'expired', 'cancelled', 'refunded')`,
    );
    await q.query(`
      CREATE TABLE orders (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        user_id uuid NOT NULL REFERENCES users(id),
        event_id uuid NOT NULL REFERENCES events(id),
        status order_status NOT NULL DEFAULT 'pending',
        currency char(3) NOT NULL,
        subtotal numeric(12, 2) NOT NULL,
        fee numeric(12, 2) NOT NULL DEFAULT 0,
        total numeric(12, 2) NOT NULL,
        stripe_checkout_session_id varchar(255) UNIQUE,
        stripe_payment_intent_id varchar(255),
        expires_at timestamptz,
        paid_at timestamptz,
        created_at timestamptz NOT NULL DEFAULT now(),
        updated_at timestamptz NOT NULL DEFAULT now()
      )`);
    await q.query(
      `CREATE INDEX orders_user_idx ON orders (user_id, created_at DESC)`,
    );
    await q.query(
      `CREATE INDEX orders_pending_expiry_idx ON orders (expires_at) WHERE status = 'pending'`,
    );

    await q.query(`
      CREATE TABLE order_items (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        order_id uuid NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
        tier_id uuid NOT NULL REFERENCES ticket_tiers(id),
        quantity smallint NOT NULL CHECK (quantity > 0),
        unit_price numeric(12, 2) NOT NULL
      )`);

    await q.query(
      `CREATE TYPE ticket_status AS ENUM ('valid', 'checked_in', 'void')`,
    );
    await q.query(`
      CREATE TABLE tickets (
        id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
        order_id uuid NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
        tier_id uuid NOT NULL REFERENCES ticket_tiers(id),
        event_id uuid NOT NULL REFERENCES events(id),
        user_id uuid NOT NULL REFERENCES users(id),
        code varchar(64) NOT NULL UNIQUE,
        status ticket_status NOT NULL DEFAULT 'valid',
        checked_in_at timestamptz,
        checked_in_by uuid REFERENCES users(id),
        created_at timestamptz NOT NULL DEFAULT now()
      )`);
    await q.query(
      `CREATE INDEX tickets_user_idx ON tickets (user_id, event_id)`,
    );
    await q.query(
      `CREATE INDEX tickets_event_idx ON tickets (event_id, status)`,
    );
  }

  async down(q: QueryRunner): Promise<void> {
    await q.query(`DROP TABLE IF EXISTS tickets`);
    await q.query(`DROP TYPE IF EXISTS ticket_status`);
    await q.query(`DROP TABLE IF EXISTS order_items`);
    await q.query(`DROP TABLE IF EXISTS orders`);
    await q.query(`DROP TYPE IF EXISTS order_status`);
    await q.query(`DROP TABLE IF EXISTS ticket_tiers`);
    await q.query(
      `ALTER TABLE venues DROP COLUMN charges_enabled, DROP COLUMN stripe_account_id`,
    );
  }
}
