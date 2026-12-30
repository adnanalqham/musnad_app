<?php
/**
 * Read-only extractor for the MUSNAD Laravel project (C:\xampp\htdocs\MUSNAD).
 * Outputs structured UTF-8 JSON to stdout (or --out=<path>) without modifying
 * the source database or any Laravel files.
 */

$laravelRoot = 'C:\\xampp\\htdocs\\MUSNAD';
$outFile = null;
foreach ($argv as $arg) {
    if (str_starts_with($arg, '--out=')) {
        $outFile = substr($arg, 6);
    } elseif (str_starts_with($arg, '--source=')) {
        $laravelRoot = substr($arg, 9);
    }
}

// Parse .env read-only for DB credentials (never print credentials!)
$envPath = $laravelRoot . DIRECTORY_SEPARATOR . '.env';
if (!file_exists($envPath)) {
    fwrite(STDERR, "ERROR: .env not found at $envPath\n");
    exit(1);
}
$env = [];
foreach (file($envPath, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES) as $line) {
    $line = trim($line);
    if ($line === '' || str_starts_with($line, '#') || !str_contains($line, '=')) {
        continue;
    }
    [$k, $v] = explode('=', $line, 2);
    $v = trim($v);
    if ((str_starts_with($v, '"') && str_ends_with($v, '"')) || (str_starts_with($v, "'") && str_ends_with($v, "'"))) {
        $v = substr($v, 1, -1);
    }
    $env[trim($k)] = $v;
}

$host = $env['DB_HOST'] ?? '127.0.0.1';
$port = $env['DB_PORT'] ?? '3306';
$db   = $env['DB_DATABASE'] ?? 'musnad';
$user = $env['DB_USERNAME'] ?? 'root';
$pass = $env['DB_PASSWORD'] ?? '';

$dsn = "mysql:host={$host};port={$port};dbname={$db};charset=utf8mb4";
$pdo = new PDO($dsn, $user, $pass, [
    PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
    PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
    PDO::ATTR_EMULATE_PREPARES => false,
    PDO::ATTR_STRINGIFY_FETCHES => false,
]);
// Enforce strictly read-only session
$pdo->exec('SET SESSION TRANSACTION READ ONLY');
$pdo->exec('SET NAMES utf8mb4');

function fetchTable(PDO $pdo, string $sql): array {
    $stmt = $pdo->query($sql);
    return $stmt->fetchAll();
}

// Public-only author projection from users (no email, password, tokens)
$authorsPublic = fetchTable($pdo, '
    SELECT id, display_name_ar, display_name_en, title_ar, title_en, bio_ar, bio_en, created_at, updated_at
    FROM users
    WHERE deleted_at IS NULL
    ORDER BY id
');

// Load MusnadAlphabetService directly from Laravel source (read-only)
require_once $laravelRoot . DIRECTORY_SEPARATOR . 'app' . DIRECTORY_SEPARATOR . 'Services' . DIRECTORY_SEPARATOR . 'MusnadAlphabetService.php';
$musnadLetters = \App\Services\MusnadAlphabetService::letters();
$musnadDivider = \App\Services\MusnadAlphabetService::wordDivider();
$epigraphyDatabases = \App\Services\MusnadAlphabetService::databases();

// Load _dimensions.json if present for verification
$dimsPath = $laravelRoot . DIRECTORY_SEPARATOR . 'storage' . DIRECTORY_SEPARATOR . 'app' . DIRECTORY_SEPARATOR . 'public' . DIRECTORY_SEPARATOR . 'media' . DIRECTORY_SEPARATOR . 'archive' . DIRECTORY_SEPARATOR . '_dimensions.json';
$dimensions = file_exists($dimsPath) ? json_decode(file_get_contents($dimsPath), true) : [];

$tables = [
    'media_assets' => 'SELECT id, uuid, title_ar, title_en, disk, path, webp_path, thumb_path, mime_type, file_size, width, height, source_url, source_institution, creator, license_name, license_url, attribution_text, accessed_at, alt_ar, alt_en, caption_ar, caption_en, location_note, is_documentary, is_ai_generated, verified_at, created_at, updated_at, deleted_at FROM media_assets WHERE deleted_at IS NULL ORDER BY id',
    'categories' => 'SELECT id, scope, slug, name_ar, name_en, description_ar, description_en, parent_id, sort_order, created_at, updated_at FROM categories ORDER BY id',
    'tags' => 'SELECT id, slug, name_ar, name_en, created_at, updated_at FROM tags ORDER BY id',
    'sources' => 'SELECT id, slug, title, author_or_institution, year, source_type, publisher, isbn_or_doi, url, accessed_at, notes_ar, notes_en, is_verified, created_at, updated_at, deleted_at FROM sources WHERE deleted_at IS NULL ORDER BY id',
    'source_citations' => 'SELECT id, source_id, citable_type, citable_id, locator, note_ar, note_en, sort_order, created_at, updated_at FROM source_citations ORDER BY id',
    'civilizations' => 'SELECT id, slug, hero_media_id, period_start_label, period_end_label, period_is_approximate, region_ar, region_en, capital_ar, capital_en, accent_color, workflow_status, sort_order, published_at, created_at, updated_at, deleted_at FROM civilizations WHERE deleted_at IS NULL ORDER BY sort_order, id',
    'civilization_translations' => 'SELECT id, civilization_id, locale, name, tagline, summary, overview_html, geography_html, timeline_json, language_script_html, economy_architecture_html, translation_status, meta_title, meta_description, last_reviewed_at, created_at, updated_at FROM civilization_translations ORDER BY civilization_id, locale',
    'historical_figures' => 'SELECT id, civilization_id, media_id, slug, name_ar, name_en, epithet_ar, epithet_en, era_label_ar, era_label_en, is_date_disputed, bio_ar, bio_en, workflow_status, published_at, created_at, updated_at, deleted_at FROM historical_figures WHERE deleted_at IS NULL ORDER BY id',
    'historical_sites' => 'SELECT id, slug, category_id, site_type, governorate_ar, governorate_en, latitude, longitude, coord_source_note, coord_is_approximate, period_label_ar, period_label_en, hero_media_id, is_featured, workflow_status, sort_order, published_at, created_at, updated_at, deleted_at FROM historical_sites WHERE deleted_at IS NULL ORDER BY sort_order, id',
    'site_translations' => 'SELECT id, historical_site_id, locale, name, excerpt, description_html, significance_html, features_html, translation_status, meta_title, meta_description, last_reviewed_at, created_at, updated_at FROM site_translations ORDER BY historical_site_id, locale',
    'civilization_site' => 'SELECT civilization_id, historical_site_id FROM civilization_site ORDER BY civilization_id, historical_site_id',
    'site_media' => 'SELECT historical_site_id, media_asset_id, sort_order, caption_ar, caption_en FROM site_media ORDER BY historical_site_id, sort_order',
    'inscriptions' => 'SELECT id, code, slug, civilization_id, historical_site_id, media_id, title_ar, title_en, script_type, writing_direction, material_ar, material_en, date_label_ar, date_label_en, current_location_ar, current_location_en, musnad_text, transliteration, translation_ar, translation_en, scholarly_note_ar, scholarly_note_en, reading_limits_ar, reading_limits_en, external_corpus_url, workflow_status, published_at, created_at, updated_at, deleted_at FROM inscriptions WHERE deleted_at IS NULL ORDER BY id',
    'authors' => 'SELECT id, slug, name_ar, name_en, bio_ar, bio_en, role_type, created_at, updated_at FROM authors ORDER BY id',
    'publishers' => 'SELECT id, slug, name_ar, name_en, country_ar, country_en, website_url, created_at, updated_at FROM publishers ORDER BY id',
    'books' => 'SELECT id, slug, category_id, civilization_id, publisher_id, cover_media_id, title_ar, original_title, publication_year, language, isbn, pages, availability_type, summary_ar, summary_en, rights_note_ar, rights_note_en, is_featured, workflow_status, published_at, created_at, updated_at, deleted_at FROM books WHERE deleted_at IS NULL ORDER BY id',
    'book_author' => 'SELECT book_id, author_id, contribution FROM book_author ORDER BY book_id, author_id',
    'book_links' => 'SELECT id, book_id, entity_name, link_type, label_ar, label_en, url, last_verified_at, needs_verification, is_active, sort_order, created_at, updated_at FROM book_links ORDER BY book_id, sort_order, id',
    'articles' => 'SELECT id, slug, category_id, civilization_id, historical_site_id, author_user_id, hero_media_id, is_featured, workflow_status, reading_minutes, published_at, last_reviewed_at, created_at, updated_at, deleted_at FROM articles WHERE deleted_at IS NULL ORDER BY id',
    'article_translations' => 'SELECT id, article_id, locale, title, excerpt, body_html, translation_status, meta_title, meta_description, last_reviewed_at, created_at, updated_at FROM article_translations ORDER BY article_id, locale',
    'article_tag' => 'SELECT article_id, tag_id FROM article_tag ORDER BY article_id, tag_id',
    'pages' => 'SELECT id, slug, title_ar, title_en, subtitle_ar, subtitle_en, body_ar_html, body_en_html, meta_description_ar, meta_description_en, is_published, show_in_footer, last_reviewed_at, created_at, updated_at FROM pages ORDER BY id',
    'menus' => 'SELECT id, location, label_ar, label_en, route_or_url, sort_order, is_active, created_at, updated_at FROM menus ORDER BY location, sort_order, id',
    'settings' => 'SELECT id, `key`, `group`, value, type, label_ar, label_en, created_at, updated_at FROM settings ORDER BY id',
];

$data = [
    'authors_public' => $authorsPublic,
];
$sourceCounts = [
    'users_public' => count($authorsPublic),
];
foreach ($tables as $name => $sql) {
    $rows = fetchTable($pdo, $sql);
    $data[$name] = $rows;
    $sourceCounts[$name] = count($rows);
}

// Parse timeline_json into actual JSON arrays inside the export
foreach ($data['civilization_translations'] as &$row) {
    if (isset($row['timeline_json']) && is_string($row['timeline_json'])) {
        $decoded = json_decode($row['timeline_json'], true);
        if (json_last_error() === JSON_ERROR_NONE) {
            $row['timeline_json'] = $decoded;
        }
    }
}
unset($row);

// Also count total source rows in Laravel DB for audit comparison (including soft-deleted check)
$rawDbCounts = [];
$allRawTables = [
    'users', 'media_assets', 'categories', 'tags', 'sources', 'source_citations',
    'civilizations', 'civilization_translations', 'historical_figures', 'historical_sites',
    'site_translations', 'civilization_site', 'site_media', 'inscriptions',
    'authors', 'publishers', 'books', 'book_author', 'book_links',
    'articles', 'article_translations', 'article_tag', 'pages', 'menus', 'settings',
];
foreach ($allRawTables as $t) {
    $rawDbCounts[$t] = (int) $pdo->query("SELECT COUNT(*) FROM `{$t}`")->fetchColumn();
}

// Normalize Musnad alphabet rows
$alphabetRows = [];
$order = 1;
foreach ($musnadLetters as $ltr) {
    $alphabetRows[] = [
        'sort_order' => $order++,
        'glyph' => $ltr['glyph'],
        'code_point' => $ltr['code'],
        'name_en' => $ltr['name_en'],
        'name_ar' => $ltr['name_ar'],
        'translit' => $ltr['translit'],
        'arabic_equiv' => $ltr['arabic'],
        'is_word_divider' => 0,
    ];
}
$alphabetRows[] = [
    'sort_order' => $order++,
    'glyph' => $musnadDivider['glyph'],
    'code_point' => $musnadDivider['code'],
    'name_en' => $musnadDivider['name_en'],
    'name_ar' => $musnadDivider['name_ar'],
    'translit' => '|',
    'arabic_equiv' => '|',
    'is_word_divider' => 1,
];

$data['musnad_alphabet'] = $alphabetRows;
$data['epigraphy_databases'] = array_values(array_map(function ($item, $idx) {
    return [
        'id' => $idx + 1,
        'name' => $item['name'],
        'institution' => $item['institution'],
        'url' => $item['url'],
        'desc_ar' => $item['desc_ar'],
        'desc_en' => $item['desc_en'],
        'sort_order' => $idx + 1,
    ];
}, $epigraphyDatabases, array_keys($epigraphyDatabases)));

$sourceCounts['musnad_alphabet'] = count($data['musnad_alphabet']);
$sourceCounts['epigraphy_databases'] = count($data['epigraphy_databases']);

// Collect enum metadata from Laravel models (read-only)
$siteTypes = [
    'temple' => ['ar' => 'معبد', 'en' => 'Temple'],
    'ancient_city' => ['ar' => 'مدينة قديمة', 'en' => 'Ancient City'],
    'water_dam' => ['ar' => 'سد أو منشأة مائية', 'en' => 'Dam & Water System'],
    'royal_complex' => ['ar' => 'منشأة ملكية', 'en' => 'Royal Complex'],
    'rock_inscription' => ['ar' => 'نقش صخري', 'en' => 'Rock Inscription'],
    'museum_collection' => ['ar' => 'متحف أو مجموعة أثرية', 'en' => 'Museum & Collection'],
];
$bookAvailability = [
    'purchase' => ['ar' => 'شراء', 'en' => 'Purchase'],
    'borrow' => ['ar' => 'استعارة', 'en' => 'Library Loan'],
    'preview' => ['ar' => 'معاينة', 'en' => 'Preview'],
    'open_reading' => ['ar' => 'قراءة مفتوحة', 'en' => 'Open Reading'],
    'bibliographic_only' => ['ar' => 'بيانات ببليوغرافية فقط', 'en' => 'Bibliographic Record'],
];

$dbVersion = (string) $pdo->query('SELECT VERSION()')->fetchColumn();

$payload = [
    'meta' => [
        'schema_version' => 1,
        'exported_at' => gmdate('Y-m-d\TH:i:s\Z'),
        'source_project' => $laravelRoot,
        'source_db_engine' => $dbVersion,
        'source_database' => $db,
        'raw_db_counts' => $rawDbCounts,
        'extracted_counts' => $sourceCounts,
        'excluded_tables' => [
            'roles', 'permissions', 'role_user', 'permission_role',
            'audit_logs', 'contact_messages', 'newsletter_subscribers',
            'sessions', 'cache', 'cache_locks', 'jobs', 'job_batches',
            'failed_jobs', 'password_reset_tokens', 'migrations',
        ],
        'excluded_columns' => [
            'users.email', 'users.email_verified_at', 'users.password',
            'users.remember_token', 'users.is_active', 'users.is_protected_super_admin',
            'users.preferred_locale', 'users.last_login_at', 'users.name',
        ],
        'reference_enums' => [
            'site_types' => $siteTypes,
            'book_availability' => $bookAvailability,
        ],
        'dimensions_archive_count' => is_array($dimensions) ? count($dimensions) : 0,
    ],
    'data' => $data,
];

$json = json_encode($payload, JSON_PRETTY_PRINT | JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR);

if ($outFile !== null) {
    $dir = dirname($outFile);
    if (!is_dir($dir)) {
        mkdir($dir, 0777, true);
    }
    file_put_contents($outFile, $json);
    fwrite(STDERR, "Exported JSON to {$outFile} (" . strlen($json) . " bytes)\n");
} else {
    echo $json;
}
