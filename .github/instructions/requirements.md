# 📄 Business Requirements Document (MVP)

**Project Name:** Chaufr  
**Version:** MVP v1.0  
**Prepared by:** Akunyili  
**Date:** August 2025  

---

## 🧠 Executive Summary

Chaufr is a peer-to-peer luxury ride-hailing platform that allows car owners to find vetted drivers to chauffeur them in their own vehicles. The MVP aims to validate the concept by enabling users to request drivers for specific events, airport trips, or personal errands, while avoiding high cab fares and parking fees.

---

## 🎯 Goals & Objectives

- Build a working MVP in OCaml using Dream and Caqti.
- Host the app on Azure using containerized deployment.
- Allow users to request drivers and view driver profiles.
- Collect feedback from early users to refine the concept.
- Showcase the MVP for startup incubator applications and job portfolio.

---

## 👥 Target Users

- Affluent car owners who prefer not to drive themselves.
- Professional drivers looking for flexible, short-term gigs.
- Event-goers, travelers, and executives needing temporary driving support.

---

## 🧩 Functional Requirements

### 1. User Registration & Login

- Users can sign up with name, email, and phone number.
- Basic login system (mock or real) with session management.

### 2. Driver Profiles

- Display driver name, vehicle type, license number, location, and availability.
- Static or mock data for MVP.

### 3. Request a Driver

- Form to input pickup location, dropoff location, time, and reason.
- Store request in PostgreSQL with status: `Requested`, `Accepted`, `Completed`.

### 4. Ride Management

- Users can view their ride history.
- Drivers can view assigned rides (optional for MVP).

### 5. Booking System

- Link users to drivers via ride requests.
- Status updates (manual or simulated).

### 6. Pricing
- Aggregate the prices from multiple ride-hailing applications (i.e bolt, in-drive, rida, uber etc) to estimate a fair price for each trip to share with the car-owner and driver.

### 7. Frontend Pages

- Home page with app description.
- Driver listing page.
- Ride request form.
- User dashboard (basic).

---

## 🗃️ Non-Functional Requirements

- **Performance:** Fast response times via Dream + OCaml.
- **Security:** Basic input validation and HTTPS via Azure Front Door.
- **Scalability:** Containerized deployment on Azure App Service.
- **Monitoring:** Azure Monitor for performance and error tracking.
- **Portability:** Docker-based build for easy deployment and sharing.

---

## 🛠️ Technical Stack

| Layer         | Technology                  |
|---------------|-----------------------------|
| Frontend      | Dream-Html (OCaml HTML)          |
| Backend       | Dream (OCaml web framework) |
| Database      | PostgreSQL via Caqti        |
| Auth          | Session-based (real using webauthn)|
| Deployment    | Docker + Azure App Service  |
| CI/CD         | GitHub Actions              |
| Monitoring    | Azure Monitor               |

---

## 📦 Deliverables

- MVP hosted on Azure with public link.
- GitHub repo with code, issues, and CI/CD pipeline.
- Screenshots or demo video for incubator submission.
- README with setup instructions and architecture overview.
