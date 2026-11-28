# Di Gröne

A web application for tracking floorball game statistics at both player and team levels.

## Technologies

This project is built with:

- Vite
- TypeScript
- React
- shadcn-ui
- Tailwind CSS
- React Router
- TanStack Query
- Recharts (for data visualization)

## Getting Started

### Prerequisites

- Node.js (v18 or higher recommended)
- npm

### Installation

```sh
# Enter the frontend application
cd frontend

# Install dependencies
npm ci

# Start the development server
npm run dev
```

The application will be available at `http://localhost:8080`

### Available Scripts

Run these commands from `frontend/`:

- `npm run dev` - Start development server
- `npm run build` - Build for production
- `npm run build:dev` - Build in development mode
- `npm run lint` - Run ESLint
- `npm run preview` - Preview production build

## Project Structure

- `/frontend` - React application, package files, and frontend build configuration
- `/frontend/src` - Frontend source code
- `/frontend/public` - Static assets and historical JSON source data retained for import reference
- `/frontend/src/components` - React components
- `/frontend/src/pages` - Page components
- `/backend` - Go API, PostgreSQL configuration, and migrations; see [backend setup](backend/README.md)
- `/.github` - Repository workflows

Shared repository files, including this README and `.gitignore`, remain at the root.
The frontend and backend will manage their dependencies and configuration separately.

## Development

This application uses React Router for navigation and TanStack Query for data management. The UI is built with shadcn-ui components and styled with Tailwind CSS.

GitHub Actions publishes frontend/backend Docker images to GHCR. See [production deployment](deploy/README.md).
The homepage and statistics page read exclusively from the Go API; see
[backend setup](backend/README.md). Statistics currently combine all seasons and
tournaments. Separate cup pages have been removed, and their old URLs redirect
to statistics. Historical Di Gröne results and player totals are preserved by the
[historical import](backend/imports/README.md).

The `/admin` page uses Keycloak login and the Go API to create players and
create/edit matches with their final scores, goals, assists, and penalties. Every
logged-in user in the configured realm can edit; no separate role is required.
Imported historical matches remain read-only in the admin UI. Public statistics
refresh after saves; sporting statistics count completed matches only.

For production, serve the frontend and proxy `/api` and `/auth` to the Go backend
on the same origin. Configure the web server to serve `index.html` for frontend
routes such as `/statistics`. Vite's development proxy is only used by
`npm run dev`; a static GitHub Pages deployment alone cannot serve the backend.
