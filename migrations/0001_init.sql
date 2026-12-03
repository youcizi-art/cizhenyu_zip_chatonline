-- ============================================================================
-- Cloudflare D1 全量初始化数据库架构 (0001_init.sql)
-- 包含：多站点与坐席权限、IM 即时通讯、系统与国际化配置、CRM 客户管理、
--       通用动态表单与模板中心、AI 知识库、轻量 CMS 内容与产品管理
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. 坐席与多站点体系
-- ----------------------------------------------------------------------------

-- 客服员工 / 管理员表
CREATE TABLE IF NOT EXISTS agents (
  id TEXT PRIMARY KEY,
  username TEXT UNIQUE NOT NULL,
  password_hash TEXT NOT NULL,
  display_name TEXT NOT NULL,
  avatar_url TEXT,
  role TEXT DEFAULT 'agent',
  status TEXT DEFAULT 'offline',
  created_at INTEGER NOT NULL
);

-- 站点实体表
CREATE TABLE IF NOT EXISTS sites (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'active',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

-- 站点绑定域名表（一个物理 host 唯一归属一个站点）
CREATE TABLE IF NOT EXISTS site_hosts (
  host TEXT PRIMARY KEY,
  site_id TEXT NOT NULL,
  is_primary INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_site_hosts_site ON site_hosts(site_id);

-- 站点级独立配置表
CREATE TABLE IF NOT EXISTS site_settings (
  site_id TEXT NOT NULL,
  key TEXT NOT NULL,
  value TEXT NOT NULL,
  PRIMARY KEY (site_id, key)
);

-- 坐席站点授权关联表
CREATE TABLE IF NOT EXISTS agent_sites (
  agent_id TEXT NOT NULL,
  site_id TEXT NOT NULL,
  PRIMARY KEY (agent_id, site_id)
);

CREATE INDEX IF NOT EXISTS idx_agent_sites_site ON agent_sites(site_id);

-- ----------------------------------------------------------------------------
-- 2. IM 即时通讯、访客足迹与专属私密会话
-- ----------------------------------------------------------------------------

-- 客户会话分组表
CREATE TABLE IF NOT EXISTS customer_groups (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  color TEXT NOT NULL DEFAULT '#07c160',
  created_at INTEGER NOT NULL
);

-- 访客会话主表（集成多站点、坐席分配、地理位置、设备与商品页面上下文）
CREATE TABLE IF NOT EXISTS conversations (
  id TEXT PRIMARY KEY,
  visitor_id TEXT NOT NULL,
  visitor_name TEXT NOT NULL,
  visitor_avatar TEXT,
  site_id TEXT,
  assigned_agent_id TEXT,
  assigned_agent_name TEXT DEFAULT NULL,
  group_id TEXT DEFAULT 'grp_default',
  tag TEXT DEFAULT NULL,
  platform TEXT DEFAULT 'web',
  status TEXT DEFAULT 'active',
  unread_agent_count INTEGER DEFAULT 0,
  unread_visitor_count INTEGER DEFAULT 0,
  last_message_text TEXT,
  last_message_time INTEGER NOT NULL,
  ip TEXT DEFAULT NULL,
  country TEXT DEFAULT NULL,
  city TEXT DEFAULT NULL,
  isp TEXT DEFAULT NULL,
  timezone TEXT DEFAULT NULL,
  page_context TEXT DEFAULT NULL,
  product_snapshot TEXT DEFAULT NULL,
  device_info TEXT DEFAULT NULL,
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_conversations_visitor ON conversations(visitor_id);
CREATE INDEX IF NOT EXISTS idx_conversations_site ON conversations(site_id);

-- 聊天消息记录表
CREATE TABLE IF NOT EXISTS messages (
  id TEXT PRIMARY KEY,
  conversation_id TEXT NOT NULL,
  sender_type TEXT NOT NULL, -- 'visitor' 或 'agent'
  sender_id TEXT NOT NULL,
  sender_name TEXT NOT NULL,
  message_type TEXT NOT NULL, -- 'text', 'emoji', 'image', 'file', 'audio', 'video'
  content TEXT NOT NULL,
  extra_json TEXT,
  status TEXT DEFAULT 'sent',
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_messages_conv ON messages(conversation_id, created_at);

-- 访客浏览轨迹日志表（支持 SPA 与多页面访问流分析）
CREATE TABLE IF NOT EXISTS visitor_journey_logs (
  id TEXT PRIMARY KEY,
  conversation_id TEXT NOT NULL,
  visitor_id TEXT NOT NULL,
  page_title TEXT,
  page_url TEXT NOT NULL,
  stay_seconds INTEGER DEFAULT 0,
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_visitor_journey_conv ON visitor_journey_logs(conversation_id, created_at);
CREATE INDEX IF NOT EXISTS idx_visitor_journey_visitor ON visitor_journey_logs(visitor_id, created_at);

-- 专属私密聊天通道表
CREATE TABLE IF NOT EXISTS private_chats (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  plain_password TEXT DEFAULT NULL,
  agent_id TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'active',
  last_message_text TEXT DEFAULT NULL,
  last_message_time INTEGER NOT NULL,
  created_at INTEGER NOT NULL,
  expires_at INTEGER DEFAULT NULL
);

-- ----------------------------------------------------------------------------
-- 3. 系统全局配置与多语言国际化 (i18n)
-- ----------------------------------------------------------------------------

-- 系统全局与默认浮窗配置表
CREATE TABLE IF NOT EXISTS settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);

-- 国际化语种表
CREATE TABLE IF NOT EXISTS i18n_languages (
  code TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  is_default INTEGER DEFAULT 0,
  created_at INTEGER NOT NULL
);

-- 国际化翻译词条表
CREATE TABLE IF NOT EXISTS i18n_translations (
  id TEXT PRIMARY KEY,
  lang_code TEXT NOT NULL,
  key TEXT NOT NULL,
  value TEXT NOT NULL,
  is_custom INTEGER DEFAULT 0,
  description TEXT,
  UNIQUE(lang_code, key)
);

-- ----------------------------------------------------------------------------
-- 4. CRM 客户档案与跟进记录
-- ----------------------------------------------------------------------------

-- CRM 客户档案表
CREATE TABLE IF NOT EXISTS crm_customers (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  contact TEXT DEFAULT NULL,
  company TEXT DEFAULT NULL,
  group_id TEXT DEFAULT NULL,
  tag TEXT DEFAULT NULL,
  stage TEXT NOT NULL DEFAULT 'lead',
  cycle_number INTEGER DEFAULT 1,
  country TEXT DEFAULT NULL,
  city TEXT DEFAULT NULL,
  ip TEXT DEFAULT NULL,
  source TEXT DEFAULT 'chat',
  source_conv_id TEXT DEFAULT NULL,
  source_url TEXT DEFAULT NULL,
  product_snapshot TEXT DEFAULT NULL,
  device_info TEXT DEFAULT NULL,
  remark TEXT DEFAULT NULL,
  owner_id TEXT DEFAULT NULL,
  owner_name TEXT DEFAULT NULL,
  owner_username TEXT DEFAULT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

-- CRM 客户跟进记录表
CREATE TABLE IF NOT EXISTS crm_followups (
  id TEXT PRIMARY KEY,
  customer_id TEXT NOT NULL,
  cycle_number INTEGER DEFAULT 1,
  agent_id TEXT NOT NULL,
  agent_name TEXT NOT NULL,
  content TEXT NOT NULL,
  next_followup_time INTEGER DEFAULT NULL,
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_crm_followups_customer ON crm_followups(customer_id, created_at);

-- ----------------------------------------------------------------------------
-- 5. 通用动态表单与表单模板中心
-- ----------------------------------------------------------------------------

-- 通用表单定义表
CREATE TABLE IF NOT EXISTS custom_forms (
  id TEXT PRIMARY KEY,
  key TEXT NOT NULL,
  site_id TEXT,
  title TEXT NOT NULL,
  description TEXT,
  allowed_domains TEXT,
  render_template TEXT DEFAULT 'standard',
  fields_json TEXT NOT NULL,
  style_config_json TEXT,
  translations_json TEXT,
  status TEXT DEFAULT 'active',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_custom_forms_key ON custom_forms(key);
CREATE INDEX IF NOT EXISTS idx_custom_forms_site ON custom_forms(site_id);
CREATE INDEX IF NOT EXISTS idx_custom_forms_site_key ON custom_forms(site_id, key);

-- 表单提交记录表
CREATE TABLE IF NOT EXISTS form_submissions (
  id TEXT PRIMARY KEY,
  form_key TEXT NOT NULL,
  form_id TEXT,
  site_id TEXT,
  visitor_id TEXT,
  data_json TEXT NOT NULL,
  ip TEXT,
  country TEXT,
  city TEXT,
  source_url TEXT,
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_form_subs_key ON form_submissions(form_key);
CREATE INDEX IF NOT EXISTS idx_form_subs_site ON form_submissions(site_id);

-- 表单模板中心表（支持跨站点共享或站点私有）
CREATE TABLE IF NOT EXISTS form_templates (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'custom',
  description TEXT,
  suggested_key TEXT,
  render_template TEXT NOT NULL DEFAULT 'standard',
  is_shared INTEGER NOT NULL DEFAULT 1,
  site_id TEXT,
  created_by TEXT,
  fields_json TEXT NOT NULL,
  style_config_json TEXT,
  translations_json TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_form_templates_shared ON form_templates(is_shared);
CREATE INDEX IF NOT EXISTS idx_form_templates_site ON form_templates(site_id);

-- ----------------------------------------------------------------------------
-- 6. 企业 AI 知识库与向量检索元数据
-- ----------------------------------------------------------------------------

-- 知识库分类表（按站点隔离）
CREATE TABLE IF NOT EXISTS kb_categories (
  id TEXT PRIMARY KEY,
  site_id TEXT NOT NULL,
  key TEXT NOT NULL,
  name TEXT NOT NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  UNIQUE(site_id, key)
);

CREATE INDEX IF NOT EXISTS idx_kb_categories_site ON kb_categories(site_id);

-- 知识库主文档表
CREATE TABLE IF NOT EXISTS kb_documents (
  id TEXT PRIMARY KEY,
  site_id TEXT,
  lang TEXT NOT NULL DEFAULT 'en',
  domain TEXT NOT NULL DEFAULT 'support',
  title TEXT NOT NULL,
  content TEXT NOT NULL,
  rel_product_id TEXT,
  tags_json TEXT,
  chunks_count INTEGER DEFAULT 0,
  status TEXT DEFAULT 'ready',
  error_message TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_kb_documents_domain ON kb_documents(domain);
CREATE INDEX IF NOT EXISTS idx_kb_documents_product ON kb_documents(rel_product_id);
CREATE INDEX IF NOT EXISTS idx_kb_documents_site ON kb_documents(site_id);
CREATE INDEX IF NOT EXISTS idx_kb_documents_lang ON kb_documents(lang);

-- 知识库向量切片详情表
CREATE TABLE IF NOT EXISTS kb_chunks (
  id TEXT PRIMARY KEY,
  document_id TEXT NOT NULL,
  domain TEXT NOT NULL DEFAULT 'support',
  chunk_index INTEGER NOT NULL,
  content TEXT NOT NULL,
  vector_id TEXT NOT NULL,
  site_id TEXT,
  lang TEXT DEFAULT 'en',
  created_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_kb_chunks_document ON kb_chunks(document_id);
CREATE INDEX IF NOT EXISTS idx_kb_chunks_vector ON kb_chunks(vector_id);
CREATE INDEX IF NOT EXISTS idx_kb_chunks_site ON kb_chunks(site_id);
CREATE INDEX IF NOT EXISTS idx_kb_chunks_lang ON kb_chunks(lang);

-- ----------------------------------------------------------------------------
-- 7. 轻量内容与产品管理系统 (CMS)
-- ----------------------------------------------------------------------------

-- CMS 分类表（文章分类 / 产品分类）
CREATE TABLE IF NOT EXISTS cms_categories (
  id TEXT PRIMARY KEY,
  site_id TEXT,
  type TEXT NOT NULL,
  slug TEXT NOT NULL,
  name_json TEXT NOT NULL,
  description_json TEXT,
  cover TEXT,
  icon TEXT,
  sort_order INTEGER DEFAULT 0,
  seo_title TEXT,
  seo_description TEXT,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_cms_categories_type ON cms_categories(type);
CREATE INDEX IF NOT EXISTS idx_cms_categories_site ON cms_categories(site_id);

-- CMS 文章表
CREATE TABLE IF NOT EXISTS cms_articles (
  id TEXT PRIMARY KEY,
  site_id TEXT,
  category_id TEXT,
  slug TEXT NOT NULL,
  cover TEXT,
  author TEXT,
  reading_time INTEGER DEFAULT 1,
  status TEXT DEFAULT 'published',
  sort_order INTEGER DEFAULT 0,
  views_count INTEGER DEFAULT 0,
  seo_title TEXT,
  seo_description TEXT,
  translations_json TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_cms_articles_category ON cms_articles(category_id);
CREATE INDEX IF NOT EXISTS idx_cms_articles_status ON cms_articles(status);
CREATE INDEX IF NOT EXISTS idx_cms_articles_site ON cms_articles(site_id);

-- CMS 产品表
CREATE TABLE IF NOT EXISTS cms_products (
  id TEXT PRIMARY KEY,
  site_id TEXT,
  category_id TEXT,
  slug TEXT NOT NULL,
  cover TEXT,
  images TEXT,
  price REAL DEFAULT 0,
  original_price REAL DEFAULT 0,
  price_currency TEXT DEFAULT 'CNY',
  sku TEXT,
  brand TEXT,
  availability TEXT DEFAULT 'in_stock',
  status TEXT DEFAULT 'active',
  sort_order INTEGER DEFAULT 0,
  seo_title TEXT,
  seo_description TEXT,
  translations_json TEXT NOT NULL,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_cms_products_category ON cms_products(category_id);
CREATE INDEX IF NOT EXISTS idx_cms_products_status ON cms_products(status);
CREATE INDEX IF NOT EXISTS idx_cms_products_site ON cms_products(site_id);

-- ============================================================================
-- 8. 初始种子数据 (Seed Data)
-- ============================================================================

-- 默认全局配置
INSERT OR IGNORE INTO settings (key, value) VALUES
('widget_title', '在线专属客服'),
('welcome_message', '您好！很高兴为您服务，请问有什么可以协助您的？'),
('primary_color', '#07c160');

-- 默认客户分组
INSERT OR IGNORE INTO customer_groups (id, name, color, created_at) VALUES
('grp_default', '普通访客', '#64748b', 1725000000000),
('grp_vip', 'VIP客户', '#f59e0b', 1725000000000),
('grp_following', '待跟进', '#3b82f6', 1725000000000),
('grp_deal', '已成交', '#10b981', 1725000000000);

-- 默认语种：简体中文（兜底）与英语
INSERT OR IGNORE INTO i18n_languages (code, name, is_default, created_at) VALUES
('zh-CN', '简体中文', 1, 1725000000000),
('en', 'English', 0, 1725000000000);

-- 默认简体中文词条
INSERT OR IGNORE INTO i18n_translations (id, lang_code, key, value) VALUES
('zh-CN:online_support', 'zh-CN', 'online_support', '在线专属客服'),
('zh-CN:online', 'zh-CN', 'online', '在线'),
('zh-CN:busy', 'zh-CN', 'busy', '忙碌'),
('zh-CN:offline', 'zh-CN', 'offline', '离线'),
('zh-CN:safe_tip', 'zh-CN', 'safe_tip', '已开启端到端安全连接，聊天记录云端保存'),
('zh-CN:welcome_default', 'zh-CN', 'welcome_default', '您好！很高兴为您服务，请问有什么可以协助您的？'),
('zh-CN:offline_default', 'zh-CN', 'offline_default', '当前坐席暂未在线，请直接留言，我们稍后将回复您。'),
('zh-CN:my_name', 'zh-CN', 'my_name', '我是：'),
('zh-CN:edit', 'zh-CN', 'edit', '修改'),
('zh-CN:save', 'zh-CN', 'save', '确定'),
('zh-CN:input_placeholder', 'zh-CN', 'input_placeholder', '输入消息，Enter 发送...'),
('zh-CN:click_to_record', 'zh-CN', 'click_to_record', '点击开始录音'),
('zh-CN:recording', 'zh-CN', 'recording', '正在录音'),
('zh-CN:send', 'zh-CN', 'send', '发送'),
('zh-CN:audio_short', 'zh-CN', 'audio_short', '说话时间太短'),
('zh-CN:mic_error', 'zh-CN', 'mic_error', '无法访问麦克风，请检查浏览器权限'),
('zh-CN:upload_failed', 'zh-CN', 'upload_failed', '上传失败，请重试'),
('zh-CN:file_download', 'zh-CN', 'file_download', '点击下载'),
('zh-CN:visitor_default_prefix', 'zh-CN', 'visitor_default_prefix', '访客');

-- 默认英文词条
INSERT OR IGNORE INTO i18n_translations (id, lang_code, key, value) VALUES
('en:online_support', 'en', 'online_support', 'Customer Support'),
('en:online', 'en', 'online', 'Online'),
('en:busy', 'en', 'busy', 'Busy'),
('en:offline', 'en', 'offline', 'Offline'),
('en:safe_tip', 'en', 'safe_tip', 'End-to-end encrypted, history saved in cloud'),
('en:welcome_default', 'en', 'welcome_default', 'Hello! How can we assist you today?'),
('en:offline_default', 'en', 'offline_default', 'Agents are currently offline. Please leave a message.'),
('en:my_name', 'en', 'my_name', 'I am: '),
('en:edit', 'en', 'edit', 'Edit'),
('en:save', 'en', 'save', 'Save'),
('en:input_placeholder', 'en', 'input_placeholder', 'Type a message, press Enter to send...'),
('en:click_to_record', 'en', 'click_to_record', 'Click to Record Voice'),
('en:recording', 'en', 'recording', 'Recording'),
('en:send', 'en', 'send', 'Send'),
('en:audio_short', 'en', 'audio_short', 'Audio too short'),
('en:mic_error', 'en', 'mic_error', 'Microphone access denied'),
('en:upload_failed', 'en', 'upload_failed', 'Upload failed, please retry'),
('en:file_download', 'en', 'file_download', 'Click to download'),
('en:visitor_default_prefix', 'en', 'visitor_default_prefix', 'Visitor');
