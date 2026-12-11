# Library Management System

A database-driven Library Management System built using **Supabase, PostgreSQL, SQL, Edge Functions, and HTML/CSS/JavaScript**.

This project was developed to demonstrate database design, authentication, access control, reservation management, backend automation, and frontend integration.

## Project Overview

The application allows users to view a book catalogue, manage reservations, and identify popular books based on borrowing activity.

It also includes automated reservation fulfilment and email notifications when a reserved book becomes available.

## Technologies Used

- **Database:** PostgreSQL
- **Backend Platform:** Supabase
- **Authentication:** Supabase Auth
- **Security:** Row Level Security (RLS)
- **Backend Functions:** Supabase Edge Functions
- **Frontend:** HTML, CSS, JavaScript
- **Email Notifications:** Resend API

## Features

### 1. Database Design
- Created members, books, and loans tables.
- Established relationships using foreign keys.
- Corrected migration errors and database column issues.
- Implemented Row Level Security policies.

### 2. Authentication and Security
- Integrated Supabase Auth with library member records.
- Restricted members and loan records to their owners.
- Enabled public read access to the book catalogue.

### 3. Book Reservations
- Created a reservations table.
- Prevented duplicate open reservations for the same member and book.
- Added database triggers to check book availability.
- Automatically fulfilled the oldest open reservation when a book was returned.

### 4. Popular Books Edge Function
Created a Supabase Edge Function that returns the three most popular books based on borrowing records.

**Live API:**

https://gomixosthqmorirzqkap.supabase.co/functions/v1/popular-books

### 5. Email Notifications
- Integrated Supabase Database Webhooks.
- Created an Edge Function for reservation email notifications.
- Integrated the Resend email API.
- Added email status tracking and error handling.
- Tested the complete reservation-to-email workflow successfully.

*Note: Email notifications were tested using Resend's testing sender. A verified custom domain is required for normal production sending.*

## Frontend

The frontend is built using HTML, CSS, and JavaScript.

It displays:

- Complete book catalogue fetched from Supabase.
- Top three popular books fetched from the Edge Function.

## Project Structure

```text
library-management-system-supabase/
│
├── migrations/
│   ├── migration.sql
│   ├── migration_002.sql
│   └── migration_003_notifications.sql
│
├── supabase/
│   └── functions/
│       ├── popular-books/
│       │   └── index.ts
│       └── reservation-email/
│           └── index.ts
│
├── index.html
├── screenshots/
└── README.md
```

## Setup Instructions

1. Create a Supabase project.
2. Run the SQL migration files in the correct order.
3. Configure Supabase Authentication and database policies.
4. Deploy the `popular-books` Edge Function.
5. Configure the required Edge Function secrets.
6. Deploy the `reservation-email` Edge Function.
7. Configure the database webhook and Resend integration.
8. Add your Supabase project URL and anon/publishable key to `index.html`.
9. Open `index.html` in a browser.

**Security:** Never expose the Supabase service-role key, Resend API key, webhook secret, or other private credentials in frontend code or public repositories.

## Testing

The following functionality was tested:

- Database migrations and table relationships.
- Authentication and Row Level Security.
- Reservation creation and duplicate prevention.
- Automatic reservation fulfilment after book return.
- Popular books Edge Function response.
- Frontend catalogue and popular books data loading.
- Email notification delivery through Resend.

## Screenshots

Add screenshots of:

- Supabase database tables.
- Reservation records and fulfilment.
- Popular books API response.
- Frontend displaying book data.
- Successful email notification.

## What I Learned

Through this project, I gained practical experience in:

- Relational database design.
- SQL migrations and constraints.
- Authentication and database security.
- PostgreSQL triggers and automation.
- Serverless backend development.
- API integration.
- Debugging and end-to-end testing.

## Author

**Bhumika**

Aspiring Software Developer

