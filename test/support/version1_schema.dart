/// Tables exactly as the first released version of the app created them.
const version1Tables = [
  '''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT
      )
''',
  '''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        birth_date TEXT,
        notes TEXT,
        created_date TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1
      )
''',
  '''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_date TEXT NOT NULL,
        display_order INTEGER DEFAULT 0
      )
''',
  '''
      CREATE TABLE services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        default_price REAL NOT NULL,
        description TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_date TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories(id)
      )
''',
  '''
      CREATE TABLE visits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        visit_date TEXT NOT NULL,
        subtotal REAL NOT NULL,
        discount_type TEXT NOT NULL DEFAULT 'FIXED',
        discount_value REAL NOT NULL DEFAULT 0,
        discount_amount REAL NOT NULL DEFAULT 0,
        final_total REAL NOT NULL,
        total_paid REAL NOT NULL DEFAULT 0,
        pending_amount REAL NOT NULL DEFAULT 0,
        payment_status TEXT NOT NULL DEFAULT 'PENDING',
        notes TEXT,
        created_date TEXT NOT NULL,
        FOREIGN KEY (customer_id) REFERENCES customers(id)
      )
''',
  '''
      CREATE TABLE visit_services (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        visit_id INTEGER NOT NULL,
        service_id INTEGER NOT NULL,
        service_name_snapshot TEXT NOT NULL,
        category_name_snapshot TEXT NOT NULL DEFAULT '',
        price REAL NOT NULL,
        quantity INTEGER NOT NULL DEFAULT 1,
        total REAL NOT NULL,
        FOREIGN KEY (visit_id) REFERENCES visits(id),
        FOREIGN KEY (service_id) REFERENCES services(id)
      )
''',
  '''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        visit_id INTEGER NOT NULL,
        payment_date TEXT NOT NULL,
        amount REAL NOT NULL,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        notes TEXT,
        FOREIGN KEY (visit_id) REFERENCES visits(id)
      )
''',
  '''
      CREATE TABLE write_offs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        visit_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        write_off_date TEXT NOT NULL,
        reason TEXT NOT NULL DEFAULT '',
        notes TEXT,
        FOREIGN KEY (visit_id) REFERENCES visits(id)
      )
''',
  '''
      CREATE TABLE expense_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1
      )
''',
  '''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        expense_category_id INTEGER NOT NULL,
        expense_date TEXT NOT NULL,
        description TEXT NOT NULL,
        amount REAL NOT NULL,
        payment_method TEXT NOT NULL DEFAULT 'CASH',
        notes TEXT,
        created_date TEXT NOT NULL,
        FOREIGN KEY (expense_category_id) REFERENCES expense_categories(id)
      )
''',
  'CREATE INDEX idx_visits_customer ON visits(customer_id)',
  'CREATE INDEX idx_visits_date ON visits(visit_date)',
  'CREATE INDEX idx_visit_services ON visit_services(visit_id)',
  'CREATE INDEX idx_payments_visit ON payments(visit_id)',
  'CREATE INDEX idx_expenses_date ON expenses(expense_date)',
];
