-- Enable pgvector extension for RAG
create extension if not exists vector with schema public;

-- 1. Companies Table
create table public.companies (
  id uuid default gen_random_uuid() primary key,
  user_id uuid references auth.users(id) on delete cascade not null,
  name text not null,
  industry text,
  tax_number text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- 2. Transactions Table
create table public.transactions (
  id uuid default gen_random_uuid() primary key,
  company_id uuid references public.companies(id) on delete cascade not null,
  type text check (type in ('income', 'expense')) not null,
  amount numeric(12, 2) not null,
  category text not null,
  date date not null,
  description text,
  status text default 'completed' check (status in ('pending', 'completed')),
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- 3. Invoices Table
create table public.invoices (
  id uuid default gen_random_uuid() primary key,
  company_id uuid references public.companies(id) on delete cascade not null,
  client_name text not null,
  amount numeric(12, 2) not null,
  due_date date not null,
  status text default 'unpaid' check (status in ('paid', 'unpaid', 'overdue')),
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- 4. Alerts Table
create table public.alerts (
  id uuid default gen_random_uuid() primary key,
  company_id uuid references public.companies(id) on delete cascade not null,
  message text not null,
  risk_level text check (risk_level in ('low', 'medium', 'high')),
  is_read boolean default false,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- 5. Financial Embeddings Table (For RAG)
create table public.financial_embeddings (
  id uuid default gen_random_uuid() primary key,
  company_id uuid references public.companies(id) on delete cascade not null,
  content text not null, -- e.g., "Invoice to ABC Corp for 5000 due on 2024-05-01"
  embedding vector(1536), -- OpenAI embedding size is 1536
  source_type text check (source_type in ('transaction', 'invoice')),
  source_id uuid not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Setup Row Level Security (RLS)
alter table public.companies enable row level security;
alter table public.transactions enable row level security;
alter table public.invoices enable row level security;
alter table public.alerts enable row level security;
alter table public.financial_embeddings enable row level security;

-- RLS Policies
create policy "Users can manage their own companies" on public.companies
  for all using (auth.uid() = user_id);

create policy "Users can manage transactions for their companies" on public.transactions
  for all using (company_id in (select id from public.companies where user_id = auth.uid()));

create policy "Users can manage invoices for their companies" on public.invoices
  for all using (company_id in (select id from public.companies where user_id = auth.uid()));

create policy "Users can read their alerts" on public.alerts
  for select using (company_id in (select id from public.companies where user_id = auth.uid()));

create policy "Users can read their embeddings" on public.financial_embeddings
  for select using (company_id in (select id from public.companies where user_id = auth.uid()));
