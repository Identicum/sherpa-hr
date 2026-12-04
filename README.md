# sherpa-hr

Web module for HR CRUD operations in [Identicum Sherpa](https://identicum.com/iga/).

## What it is

`sherpa-hr` is a small, self-contained Flask application that simulates a company's **authoritative HR source** — the kind of system that, in a real deployment, would feed identity lifecycle events (joiners/movers/leavers) into an IGA/IDM platform such as MidPoint.

It is a **satellite component** of Sherpa, Identicum's internal suite of reusable building blocks and demo/PoC assets built around our open-source IAM stack (Keycloak, Evolveum MidPoint, Gluu/Janssen). It is not sold or deployed at customers as-is; its purpose is to give sales, delivery, and engineering a realistic, disposable "source of truth" to connect to during demos, PoCs, and internal testing of provisioning/de-provisioning flows.

## Data model

The app models a simple organization:

- **Department** — organizational unit (`name`, `description`, `code`). Departments form a hierarchy: each has a `department_type` (e.g. Division, Team) and an optional `parent` Department, with `top_level` marking root departments (no parent) versus nested ones (parent required). Exposes computed `manager_employee_id`/`manager_person_id` — the Employee (and the Person it references) with `department_relation = MANAGER` in that Department, or `null` if the Department currently has no manager.
- **Position** — a job title (`name`, `description`, `code`), independent of any Department.
- **Person** — an individual, uniquely identified by `id_number` and `tax_id`, with personal and (optional) organizational contact info (`personal_email`, `org_email`, `username`) and optional demographic data (`gender` — `M`/`F`/`O`, `birthdate`).
- **Employee** — a work relationship linking a Person to a Position and a Department, with `start_date`/`end_date` and a `department_relation` (`MANAGER`/`MEMBER`) describing their standing in that Department. A Department can have at most one Employee with `department_relation = MANAGER`.
- **Contractor** — a work relationship linking a Person to a Department and an external `company_name`, also with `start_date`/`end_date`. Contractors cannot be a Department's manager.

A Person can have at most one Employee and/or one Contractor relationship. Deleting a Person is blocked while related Employee or Contractor relationships exist. Deleting a Department is blocked while it has assigned Employees, Contractors, or child Departments.

Four read-only SQL views compute derived/aggregated data (see [db/hr_0.sql](db/hr_0.sql)):

- `vw_department` — join Department with its `department_type`, its parent Department's name, and the Employee (if any) with `department_relation = MANAGER` in that Department, exposing `manager_employee_id`/`manager_person_id`/`manager_first_name`/`manager_last_name` (`null` when there's no manager). This view is the one exposed through the read-only `DepartmentData` API/model.
- `vw_employee` / `vw_contractor` — join Person with their Employee/Contractor row and compute a `status` (`A`ctive / `I`nactive) from `start_date`/`end_date` against `CURRENT_DATE`.
- `vw_persondata` — one row per Person, unioning the Employee and Contractor views and picking the most recent relationship. Persons with no relationship at all still appear, with `status` defaulting to `'I'`. This view is the one exposed through the read-only `PersonData` API/model — the intended integration point for external systems that just need "who is this person, and what's their current status."

## Application structure

- **Flask + SQLAlchemy** ([app/main.py](app/main.py), [app/models.py](app/models.py)) — app factory registers one Blueprint per resource.
- **Marshmallow** ([app/schemas.py](app/schemas.py)) — serialization schemas, also used to auto-generate Swagger definitions.
- **Flasgger** — serves interactive API docs at `/apidocs/`.
- **Bootstrap 5** server-rendered templates ([app/templates/](app/templates/)) — a minimal nav bar with a page per resource (Persons, Departments, Positions, Employees, Contractors) plus a link to Swagger.
- **Works offline** — Bootstrap and Bootstrap Icons are bundled in [app/static/vendor/](app/static/vendor/) (versions in `VERSIONS`) and served by the app, and the Swagger UI loads no web fonts, so a workstation without internet access sees the app correctly. To upgrade a library, change its version in [scripts/update_vendor.py](scripts/update_vendor.py), run `python3 scripts/update_vendor.py` and commit the result. The smoke test fails if a page loads CSS or JS from the internet.
- **PostgreSQL** — schema and views ([db/hr_0.sql](db/hr_0.sql)) plus seed data (Beatles + a couple of contractors, [db/hr_data.sql](db/hr_data.sql)) loaded on first container start.

### Web UI (`/persons`, `/departments`, `/positions`, `/employees`, `/contractors`)

Full CRUD (list/add/edit/delete) via server-rendered HTML forms, one Blueprint per resource (see [app/blueprints/](app/blueprints/)).

`/departments` lists only top-level (root) departments; clicking one opens a card-based detail view showing that department (name, type, code, description) alongside a mini-card for its parent (if any) and mini-cards for its children (if any), letting you drill up/down the org hierarchy. The detail card offers edit and, when the department has no children, delete actions.

### REST API

All endpoints are documented in a Swagger using Flasgger docstrings and browsable at `/apidocs/`.