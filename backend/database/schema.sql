-- StudyMate: Student Study and Assignment Manager
-- Database Schema for XAMPP MySQL / phpMyAdmin Import

CREATE DATABASE IF NOT EXISTS `studymate_db`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE `studymate_db`;

-- --------------------------------------------------------
-- 1. Table: users
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `users` (
  `user_id` INT NOT NULL AUTO_INCREMENT,
  `name` VARCHAR(100) NOT NULL,
  `email` VARCHAR(150) NOT NULL,
  `password_hash` VARCHAR(255) NOT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`user_id`),
  UNIQUE KEY `uq_users_email` (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- 2. Table: subjects
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `subjects` (
  `subject_id` INT NOT NULL AUTO_INCREMENT,
  `user_id` INT NOT NULL,
  `name` VARCHAR(100) NOT NULL,
  `code` VARCHAR(20) NOT NULL,
  `description` TEXT NULL,
  PRIMARY KEY (`subject_id`),
  KEY `idx_subjects_user_id` (`user_id`),
  CONSTRAINT `fk_subjects_user`
    FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- 3. Table: assignments
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `assignments` (
  `assignment_id` INT NOT NULL AUTO_INCREMENT,
  `user_id` INT NOT NULL,
  `subject_id` INT NOT NULL,
  `title` VARCHAR(150) NOT NULL,
  `description` TEXT NULL,
  `due_date` DATETIME NULL,
  `estimated_hours` INT NOT NULL DEFAULT 2,
  `status` ENUM('pending', 'completed') NOT NULL DEFAULT 'pending',
  PRIMARY KEY (`assignment_id`),
  KEY `idx_assignments_user_status` (`user_id`, `status`),
  KEY `idx_assignments_subject_id` (`subject_id`),
  KEY `idx_assignments_due_date` (`due_date`),
  CONSTRAINT `fk_assignments_user`
    FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT `fk_assignments_subject`
    FOREIGN KEY (`subject_id`) REFERENCES `subjects` (`subject_id`)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- 4. Table: study_sessions
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `study_sessions` (
  `session_id` INT NOT NULL AUTO_INCREMENT,
  `user_id` INT NOT NULL,
  `subject_id` INT NOT NULL,
  `duration_minutes` INT NOT NULL,
  `study_date` DATE NOT NULL,
  PRIMARY KEY (`session_id`),
  KEY `idx_study_sessions_user_date` (`user_id`, `study_date`),
  KEY `idx_study_sessions_subject_id` (`subject_id`),
  CONSTRAINT `fk_study_sessions_user`
    FOREIGN KEY (`user_id`) REFERENCES `users` (`user_id`)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT `fk_study_sessions_subject`
    FOREIGN KEY (`subject_id`) REFERENCES `subjects` (`subject_id`)
    ON DELETE CASCADE
    ON UPDATE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
