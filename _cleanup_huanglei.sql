\set ON_ERROR_STOP on
BEGIN;

CREATE TEMP TABLE _acct(id uuid PRIMARY KEY) ON COMMIT DROP;
INSERT INTO _acct(id) VALUES
 ('f30a61ab-7acd-4a7a-951d-3d766474dd49'),
 ('efc2f10d-e0a6-4db5-ad52-ab6d286436ac'),
 ('74f89bcd-7e7e-4cd2-b75f-fd32987016cb');

CREATE TEMP TABLE _fam AS SELECT id FROM health_families WHERE owner_account_id IN (SELECT id FROM _acct);
CREATE TEMP TABLE _pat AS SELECT id FROM patients WHERE account_id IN (SELECT id FROM _acct);
CREATE TEMP TABLE _mem AS SELECT id FROM family_members WHERE account_id IN (SELECT id FROM _acct) OR patient_id IN (SELECT id FROM _pat) OR family_id IN (SELECT id FROM _fam);
CREATE TEMP TABLE _conv AS SELECT id FROM conversations WHERE user_id IN (SELECT id FROM _acct);
CREATE TEMP TABLE _cons AS SELECT id FROM coach_consultations WHERE user_account_id IN (SELECT id FROM _acct) OR coach_account_id IN (SELECT id FROM _acct) OR member_id IN (SELECT id FROM _mem) OR family_id IN (SELECT id FROM _fam);
CREATE TEMP TABLE _goal AS SELECT id FROM health_goals WHERE member_id IN (SELECT id FROM _mem);
CREATE TEMP TABLE _dev AS SELECT id FROM member_devices WHERE member_id IN (SELECT id FROM _mem);
CREATE TEMP TABLE _doc AS SELECT id FROM health_documents WHERE member_id IN (SELECT id FROM _mem) OR uploaded_by_account_id IN (SELECT id FROM _acct);
CREATE TEMP TABLE _case AS SELECT id FROM medical_cases WHERE patient_id IN (SELECT id FROM _pat);
CREATE TEMP TABLE _inv AS SELECT id FROM family_invites WHERE inviter_account_id IN (SELECT id FROM _acct) OR family_id IN (SELECT id FROM _fam);
CREATE TEMP TABLE _check AS SELECT id FROM health_checkups WHERE member_id IN (SELECT id FROM _mem);

DELETE FROM messages WHERE conversation_id IN (SELECT id FROM _conv);
DELETE FROM conversation_member_links WHERE conversation_id IN (SELECT id FROM _conv) OR member_id IN (SELECT id FROM _mem) OR family_id IN (SELECT id FROM _fam);
DELETE FROM coach_consultation_messages WHERE sender_account_id IN (SELECT id FROM _acct) OR consultation_id IN (SELECT id FROM _cons);
DELETE FROM health_checkup_items WHERE member_id IN (SELECT id FROM _mem) OR checkup_id IN (SELECT id FROM _check);
DELETE FROM health_tasks WHERE member_id IN (SELECT id FROM _mem) OR goal_id IN (SELECT id FROM _goal);
DELETE FROM device_sync_logs WHERE member_id IN (SELECT id FROM _mem) OR device_id IN (SELECT id FROM _dev);
DELETE FROM wearable_metrics WHERE member_id IN (SELECT id FROM _mem) OR device_id IN (SELECT id FROM _dev);
DELETE FROM wearable_workouts WHERE member_id IN (SELECT id FROM _mem) OR device_id IN (SELECT id FROM _dev);
DELETE FROM prescription_recommendations WHERE user_id IN (SELECT id FROM _acct) OR case_id IN (SELECT id FROM _case);
DELETE FROM invite_redemptions WHERE account_id IN (SELECT id FROM _acct) OR family_id IN (SELECT id FROM _fam) OR invite_id IN (SELECT id FROM _inv);

DELETE FROM clinical_audit_events WHERE user_id IN (SELECT id FROM _acct) OR member_id IN (SELECT id FROM _mem);
DELETE FROM clinical_consents WHERE user_id IN (SELECT id FROM _acct) OR member_id IN (SELECT id FROM _mem);
DELETE FROM clinical_consultations WHERE user_id IN (SELECT id FROM _acct) OR member_id IN (SELECT id FROM _mem);
DELETE FROM clinical_escalations WHERE user_id IN (SELECT id FROM _acct) OR member_id IN (SELECT id FROM _mem);
DELETE FROM clinical_questionnaires WHERE user_id IN (SELECT id FROM _acct) OR member_id IN (SELECT id FROM _mem);
DELETE FROM clinical_privacy_requests WHERE user_id IN (SELECT id FROM _acct);

DELETE FROM conversations WHERE id IN (SELECT id FROM _conv);
DELETE FROM coach_consultations WHERE id IN (SELECT id FROM _cons);
DELETE FROM health_checkups WHERE id IN (SELECT id FROM _check);
DELETE FROM health_goals WHERE id IN (SELECT id FROM _goal);
DELETE FROM member_devices WHERE id IN (SELECT id FROM _dev);
DELETE FROM health_documents WHERE id IN (SELECT id FROM _doc);
DELETE FROM medical_cases WHERE id IN (SELECT id FROM _case);
DELETE FROM family_invites WHERE id IN (SELECT id FROM _inv);

DELETE FROM membership_orders WHERE account_id IN (SELECT id FROM _acct) OR family_id IN (SELECT id FROM _fam);
DELETE FROM membership_entitlements WHERE account_id IN (SELECT id FROM _acct) OR family_id IN (SELECT id FROM _fam);
DELETE FROM account_activities WHERE account_id IN (SELECT id FROM _acct);
DELETE FROM account_refresh_tokens WHERE account_id IN (SELECT id FROM _acct);
DELETE FROM user_states WHERE user_id IN (SELECT id FROM _acct);
DELETE FROM user_model_preferences WHERE user_id IN (SELECT id FROM _acct);
DELETE FROM user_provider_configs WHERE user_id IN (SELECT id FROM _acct);
DELETE FROM tongue_analysis WHERE user_id IN (SELECT id FROM _acct);
DELETE FROM member_profile_versions WHERE member_id IN (SELECT id FROM _mem);
DELETE FROM member_personas WHERE member_id IN (SELECT id FROM _mem);
DELETE FROM member_profiles WHERE member_id IN (SELECT id FROM _mem);
DELETE FROM profile_updates WHERE member_id IN (SELECT id FROM _mem);
DELETE FROM health_events WHERE member_id IN (SELECT id FROM _mem);
DELETE FROM family_members WHERE id IN (SELECT id FROM _mem);
DELETE FROM health_families WHERE id IN (SELECT id FROM _fam);
DELETE FROM patients WHERE id IN (SELECT id FROM _pat);
DELETE FROM accounts WHERE id IN (SELECT id FROM _acct);

COMMIT;
