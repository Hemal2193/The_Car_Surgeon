-- ============================================================================
-- SQL Migration: Business Profiles, Invoice Snapshots & Asset Storage RLS
-- ============================================================================
-- Run this in your Supabase SQL Editor (Dashboard > SQL Editor)
-- ============================================================================

-- 1. Create business_profiles table
CREATE TABLE IF NOT EXISTS public.business_profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  garage_name TEXT NOT NULL,
  tagline TEXT,
  contact_number TEXT NOT NULL,
  alt_contact_number TEXT,
  email TEXT,
  address TEXT NOT NULL,
  is_gst_registered BOOLEAN NOT NULL DEFAULT false,
  gstin TEXT,
  pan_number TEXT,
  bank_name TEXT,
  account_holder_name TEXT,
  account_number TEXT,
  ifsc_code TEXT,
  logo_url TEXT,
  signature_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- 2. Preserve historical business & tax snapshot on issued invoices
ALTER TABLE public.invoices
  ADD COLUMN IF NOT EXISTS business_snapshot JSONB;

-- 3. Enable RLS on business_profiles and isolate per authenticated user
ALTER TABLE public.business_profiles ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can manage own business profile"
  ON public.business_profiles;

CREATE POLICY "Users can manage own business profile"
  ON public.business_profiles
  FOR ALL
  USING (user_id = auth.uid())
  WITH CHECK (user_id = auth.uid());

-- 4. Private Storage bucket for garage logos & authorized signatures
INSERT INTO storage.buckets (id, name, public)
VALUES ('business-assets', 'business-assets', false)
ON CONFLICT (id) DO NOTHING;

-- 5. Isolate uploaded logos & signatures in storage.objects by first folder = auth.uid()
DROP POLICY IF EXISTS "Users can view own business assets"
  ON storage.objects;
DROP POLICY IF EXISTS "Users can upload own business assets"
  ON storage.objects;
DROP POLICY IF EXISTS "Users can update own business assets"
  ON storage.objects;
DROP POLICY IF EXISTS "Users can delete own business assets"
  ON storage.objects;

CREATE POLICY "Users can view own business assets"
  ON storage.objects
  FOR SELECT
  USING (
    bucket_id = 'business-assets'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "Users can upload own business assets"
  ON storage.objects
  FOR INSERT
  WITH CHECK (
    bucket_id = 'business-assets'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "Users can update own business assets"
  ON storage.objects
  FOR UPDATE
  USING (
    bucket_id = 'business-assets'
    AND (storage.foldername(name))[1] = auth.uid()::text
  )
  WITH CHECK (
    bucket_id = 'business-assets'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );

CREATE POLICY "Users can delete own business assets"
  ON storage.objects
  FOR DELETE
  USING (
    bucket_id = 'business-assets'
    AND (storage.foldername(name))[1] = auth.uid()::text
  );
