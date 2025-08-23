# Chaufr MVP Development Plan

**Version:** 1.0  
**Date:** August 23, 2025  
**Status:** Phase 2 - Core Implementation  

---

## 🎯 Executive Summary

Based on the current state analysis and requirements, Chaufr needs focused development across **database connectivity**, **authentication**, **core user flows**, and **Progressive Web App** capabilities. The Azure infrastructure and containerization foundation are established, requiring completion of core application logic.

## 📊 Current State Assessment

### ✅ **Completed (Foundation)**
- ✅ Azure infrastructure setup (Container Registry, App Service, PostgreSQL)
- ✅ Docker containerization with multi-stage builds
- ✅ GitHub Actions CI/CD pipeline
- ✅ Basic OCaml project structure with Dune
- ✅ Type-safe data models (`User`, `Driver`, `Ride`)
- ✅ Database schema definition (`sql/init.sql`)
- ✅ OpenTelemetry observability foundation

### ❌ **Missing (Critical)**
- ❌ Database connection implementation
- ❌ Request handlers (authentication, rides, drivers)
- ❌ View rendering system (TyXML integration)
- ❌ WebAuthn/Passkeys authentication
- ❌ Progressive Web App manifest and service worker
- ❌ Functional routing system
- ❌ Static asset serving

---

## 🚀 Development Phases

## **Phase 1: Database & Core Infrastructure** *(Days 1-3)*

### **1.1 Database Layer Implementation**
```ocaml
(* Priority: HIGH | Effort: Medium *)
```

**Files to Implement:**
- `lib/server/database/connection.ml` - PostgreSQL connection pool with Caqti
- `lib/server/database/queries.ml` - Prepared statements for CRUD operations
- `lib/server/database/migrations.ml` - Schema management

**Key Features:**
- Connection pooling with error handling
- Prepared statements for `users`, `drivers`, `rides` tables
- Migration system for schema updates
- Database health checks integration

### **1.2 Model Enhancement**
```ocaml
(* Priority: MEDIUM | Effort: Low *)
```

**Updates Required:**
- Add validation functions to models
- Implement database serialization/deserialization
- Add `Result` types for error handling
- Create model conversion utilities

### **1.3 Configuration System**
```ocaml
(* Priority: MEDIUM | Effort: Low *)
```

**Files to Complete:**
- `config/database.ml` - Database configuration management
- `config/server.ml` - Server configuration
- `config/telemetry.ml` - OpenTelemetry setup

---

## **Phase 2: Authentication & Security** *(Days 4-6)*

### **2.1 WebAuthn/Passkeys Integration**
```ocaml
(* Priority: HIGH | Effort: High *)
```

**Implementation Strategy:**
- Follow `yawaramin/webauthn` example pattern
- Integrate with existing `User` model
- Store passkey credentials in PostgreSQL
- Implement session management with Dream

**Key Components:**
- `lib/server/handlers/auth.ml` - WebAuthn registration/authentication
- Passkey storage in database
- Session management middleware
- Traditional email/password fallback

### **2.2 Security Middleware**
```ocaml
(* Priority: MEDIUM | Effort: Medium *)
```

**Features:**
- CSRF protection
- Input validation and sanitization
- Rate limiting for authentication endpoints
- Secure headers (HSTS, CSP, etc.)

---

## **Phase 3: Core Application Logic** *(Days 7-10)*

### **3.1 Request Handlers**
```ocaml
(* Priority: HIGH | Effort: High *)
```

**Files to Implement:**
- `lib/server/handlers/rides.ml` - Ride request management
- `lib/server/handlers/drivers.ml` - Driver profile management
- `lib/server/handlers/request.ml` - HTTP request utilities

**Key Features:**
- Create, read, update ride requests
- Driver availability management
- Ride status transitions
- Error handling with proper HTTP codes

### **3.2 Router Integration**
```ocaml
(* Priority: HIGH | Effort: Medium *)
```

**Updates to:**
- `lib/server/router.ml` - Complete routing implementation
- `bin/main.ml` - Integrate router with existing health checks

**Route Structure:**
```
GET  /                    - Home page
GET  /auth/register       - Registration page
POST /auth/register       - WebAuthn registration
GET  /auth/login          - Login page  
POST /auth/login          - Authentication
GET  /drivers             - Driver listings
GET  /request             - Ride request form
POST /api/rides           - Create ride request
GET  /dashboard           - User dashboard
```

---

## **Phase 4: Frontend & Views** *(Days 11-14)*

### **4.1 View Rendering System**
```ocaml
(* Priority: HIGH | Effort: High *)
```

**Files to Implement:**
- `lib/server/views/_layouts/base.ml` - Base HTML layout
- `lib/server/views/_layouts/main.ml` - Main application layout
- `lib/server/views/_layouts/auth.ml` - Authentication layout
- `lib/server/views/pages/home.ml` - Landing page
- `lib/server/views/pages/dashboard.ml` - User dashboard
- `lib/server/views/pages/drivers.ml` - Driver listings

**Key Features:**
- TyXML type-safe HTML generation
- Component composition system (already partially implemented)
- Responsive design with existing CSS framework
- Form handling and validation

### **4.2 Progressive Web App Implementation**
```json
/* Priority: HIGH | Effort: Medium */
```

**New Files:**
- `static/manifest.json` - PWA manifest
- `static/sw.js` - Service worker for offline functionality
- PWA installation prompts in views

**PWA Features:**
- Installable on mobile devices
- Offline fallback pages
- Asset caching strategy
- Push notification foundation

---

## **Phase 5: Integration & Polish** *(Days 15-18)*

### **5.1 OpenTelemetry Integration**
```ocaml
(* Priority: MEDIUM | Effort: Medium *)
```

**Implementation:**
- Request tracing across handlers
- Database query performance monitoring
- Error tracking and alerting
- Custom metrics for business logic

### **5.2 Static Asset Management**
```ocaml
(* Priority: MEDIUM | Effort: Low *)
```

**Files to Update:**
- `lib/client/assets.ml` - Asset serving utilities
- Integration with Azure Blob Storage
- Asset optimization and caching

### **5.3 Testing Implementation**
```ocaml
(* Priority: MEDIUM | Effort: Medium *)
```

**Test Files:**
- `test/test_database.ml` - Database layer tests
- `test/test_handlers.ml` - Handler unit tests
- `test/test_model.ml` - Model validation tests
- Integration tests for authentication flow

---

## **Phase 6: Deployment & Optimization** *(Days 19-21)*

### **6.1 Production Readiness**
- Environment-specific configuration
- Database migration scripts
- Health check enhancements
- Performance optimization

### **6.2 Azure Integration**
- Azure Monitor dashboard setup
- Application Insights integration
- Blob Storage for file uploads
- Azure Front Door configuration

### **6.3 Documentation & Demo**
- API documentation
- Deployment guide updates
- Demo video creation
- Incubator presentation materials

---

## 🏗️ Architecture Integration

### **Database Architecture**
Following the Azure architecture diagram:
- Azure Database for PostgreSQL integration
- Connection pooling through private subnet
- Automated backups and monitoring

### **Application Architecture**
- Containerized OCaml application on Azure App Service
- Static assets served via Azure Blob Storage
- Azure Container Registry for image management
- Azure Monitor for observability

### **Security Architecture**
- WebAuthn/Passkeys for modern authentication
- Traditional password fallback
- Azure Front Door with WAF protection
- HTTPS enforcement

---

## 📈 Success Metrics

### **Technical Metrics**
- [ ] Application startup time < 5 seconds
- [ ] Database queries < 100ms average
- [ ] 99.9% uptime on Azure
- [ ] PWA Lighthouse score > 90

### **Business Metrics**
- [ ] User registration flow completion
- [ ] Driver request submission success
- [ ] Authentication conversion rate
- [ ] Mobile installation rate

### **Development Metrics**
- [ ] All tests passing
- [ ] Zero critical security vulnerabilities
- [ ] Code coverage > 80%
- [ ] Documentation completeness

---

## 🚨 Risk Mitigation

### **Technical Risks**
- **Database Connection Issues**: Implement robust connection pooling and retry logic
- **WebAuthn Browser Support**: Provide email/password fallback
- **Azure Service Limits**: Monitor usage and implement appropriate scaling

### **Timeline Risks**
- **Complex Authentication**: Start with simple session-based auth, add WebAuthn incrementally
- **View Complexity**: Use existing CSS framework to minimize frontend work
- **Integration Issues**: Maintain modular architecture for easier debugging

---

## 🎯 Next Immediate Actions

1. **Start Phase 1** - Implement `lib/server/database/connection.ml`
2. **Set up local development** - Ensure PostgreSQL connectivity
3. **Complete basic CRUD** - Get ride requests working end-to-end
4. **Deploy incremental updates** - Use existing CI/CD for rapid iteration

This plan prioritizes **core functionality** over polish to achieve **MVP validation quickly** while building toward the **full vision** outlined in the requirements.
