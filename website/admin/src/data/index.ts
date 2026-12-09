// The data layer the screens use. `@data-impl` is ./mock in dev, tests and
// `npm run build:preview`, and ./live in the production build (vite.config.ts).
export {
  IS_PREVIEW,
  resetSampleData,
  activityRepo,
  androidRepo,
  contentRepo,
  mediaRepo,
  plansRepo,
  releaseRepo,
  sessionRepo,
  supportRepo
} from '@data-impl';

// Authored by: Moazzam Samoo
